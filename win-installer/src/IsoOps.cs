using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;

namespace AnuraInstaller
{
    public sealed class ProcResult
    {
        public int ExitCode;
        public string StdOut;
        public string StdErr;
        public bool TimedOut;
    }

    // Windows no deja quitarle a C: los MB que hacen falta (sin haber tocado ningún disco).
    public sealed class ShrinkSpaceException : Exception
    {
        public readonly long AvailableMb;
        public readonly long FreeMb;
        public readonly long NeededMb;

        public ShrinkSpaceException(long availableMb, long freeMb, long neededMb)
            : base(BuildMessage(availableMb, freeMb, neededMb))
        {
            NeededMb = neededMb;
            AvailableMb = availableMb;
            FreeMb = freeMb;
        }

        public bool LacksFreeSpace { get { return FreeMb >= 0 && FreeMb < NeededMb + 1024; } }

        private static string BuildMessage(long availableMb, long freeMb, long neededMb)
        {
            if (freeMb >= 0 && freeMb < neededMb + 1024)
                return "Windows solo puede quitarle " + availableMb + " MB a C: y hacen falta " + neededMb +
                       " MB. C: tiene poco espacio libre: libera " + (neededMb / 1024 + 1) + " GB o reserva menos para AnuraOS y vuelve a intentarlo, o usa el modo «Grabar en pendrive USB». No se modificó ningún disco.";
            return "Windows solo puede quitarle " + availableMb + " MB a C: y hacen falta " + neededMb +
                   " MB. No es falta de espacio libre: hay archivos de sistema que no se pueden mover cerca del final de C:. No se modificó ningún disco.";
        }
    }

    public static class IsoOps
    {
        private const string PowerRegPath = @"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Power";
        private const string HiberbootValueName = "HiberbootEnabled";
        private const string HiberbootBackupFile = "anura-hiberboot-orig.txt";
        private const string LegacyHiberbootBackupFile = "ranitax-hiberboot-orig.txt";
        private const string BcdGuidFile = "anura-bcd-guid.txt";
        private const string LegacyBcdGuidFile = "ranitax-bcd-guid.txt";

        public const string TempLabel = "ANURABOOT";
        public const string LegacyTempLabel = "RANITAXBOOT";

        public const long RequiredShrinkMb = 5120;
        public const long TempPartitionMb = 5500;
        public const int MinReserveGb = 60;          // lo que piden la web y el instalador
        public const int WindowsBreathingGb = 20;    // libre que se le deja a Windows para que siga actualizándose

        public static long NeededShrinkMb(long reserveMb) { return reserveMb > 0 ? reserveMb + TempPartitionMb : RequiredShrinkMb; }

        // Máximo que se puede ofrecer para AnuraOS, en pasos de 5 GB; 0 si no alcanza para el mínimo.
        public static int MaxReserveGb(double freeGb)
        {
            int max = (int)Math.Floor((freeGb - TempPartitionMb / 1024.0 - WindowsBreathingGb) / 5.0) * 5;
            return max >= MinReserveGb ? max : 0;
        }
        private const string MemoryMgmtKey = @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management";
        private const string PowerKey = @"SYSTEM\CurrentControlSet\Control\Power";
        public const string ResumeTaskName = "AnuraOS-continuar";
        public const string LegacyResumeTaskName = "RanitaxOS-continuar";

        // parte de la ISO que ya está en la partición temporal (0 a 1); -1 si aún no se puede leer
        public static double CopiedFraction(string letter, long isoBytes)
        {
            try
            {
                DriveInfo d = new DriveInfo(letter);
                return isoBytes <= 0 ? -1 : Math.Max(0, Math.Min(1, (d.TotalSize - d.TotalFreeSpace) / (double)isoBytes));
            }
            catch (IOException) { return -1; }
            catch (UnauthorizedAccessException) { return -1; }
        }

        private static string FreeUpStateFile
        {
            get
            {
                return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "AnuraOS", "liberar-c.txt");
            }
        }

        private static string LegacyFreeUpStateFile
        {
            get
            {
                return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "RanitaxOS", "liberar-c.txt");
            }
        }

        private static string ActiveFreeUpStateFile()
        {
            if (File.Exists(FreeUpStateFile)) return FreeUpStateFile;
            if (File.Exists(LegacyFreeUpStateFile)) return LegacyFreeUpStateFile;
            return null;
        }

        public static bool HasPendingFreeUp { get { return ActiveFreeUpStateFile() != null; } }

        private static RegistryKey OpenLocalMachine(string subKey, bool writable)
        {
            RegistryKey hklm = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, Environment.Is64BitOperatingSystem ? RegistryView.Registry64 : RegistryView.Default);
            return hklm.OpenSubKey(subKey, writable);
        }

        private static string[] ReadPagingFiles()
        {
            using (RegistryKey k = OpenLocalMachine(MemoryMgmtKey, false))
            {
                object v = k == null ? null : k.GetValue("PagingFiles");
                string[] arr = v as string[];
                if (arr != null) return arr;
                string s = v as string;
                return string.IsNullOrEmpty(s) ? new string[0] : new[] { s };
            }
        }

        private static void WritePagingFiles(string[] entries)
        {
            using (RegistryKey k = OpenLocalMachine(MemoryMgmtKey, true))
            {
                if (k == null) throw new InvalidOperationException("No se pudo abrir la configuración de memoria virtual del Registro.");
                k.SetValue("PagingFiles", entries, RegistryValueKind.MultiString);
            }
        }

        private static bool PagingEntryOnC(string entry)
        {
            string e = (entry ?? "").Trim();
            return e.StartsWith("c:", StringComparison.OrdinalIgnoreCase) || e.StartsWith("?:", StringComparison.Ordinal);
        }

        private static int ReadHibernateEnabled()
        {
            using (RegistryKey k = OpenLocalMachine(PowerKey, false))
            {
                object v = k == null ? null : k.GetValue("HibernateEnabled");
                return (v is int) ? (int)v : -1;
            }
        }

        public static long CDriveFreeMb()
        {
            try { return new DriveInfo("C").AvailableFreeSpace / (1024L * 1024L); }
            catch { return -1; }
        }

        public static async Task<long> QueryShrinkMaxMbAsync(Action<string> onLog, CancellationToken ct)
        {
            string queryScript = Path.Combine(Path.GetTempPath(), "anura-querymax.txt");
            File.WriteAllText(queryScript, "select volume C\r\nshrink querymax\r\nexit", Encoding.ASCII);
            try
            {
                ProcResult qRes = await RunProcessWithTimeoutAsync(SystemExe("diskpart.exe"), "/s \"" + queryScript + "\"", 180000, onLog, ct);
                return (qRes.TimedOut || qRes.ExitCode != 0) ? -1 : ParseShrinkQueryMaxMb(qRes.StdOut);
            }
            finally
            {
                try { File.Delete(queryScript); } catch { }
            }
        }

        public static async Task<bool> FreeUpShrinkSpaceAsync(long neededMb, Action<string> onLog, CancellationToken ct)
        {
            string activeFile = ActiveFreeUpStateFile();
            if (activeFile == null)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(FreeUpStateFile));
                File.WriteAllText(FreeUpStateFile,
                    "HibernateEnabled=" + ReadHibernateEnabled() + "\r\n" +
                    "HiberfilExisted=" + (File.Exists(@"C:\hiberfil.sys") ? "1" : "0") + "\r\n" +
                    "PagingFiles=" + string.Join("|", ReadPagingFiles()) + "\r\n" +
                    "PagingFilesChanged=0\r\n",
                    new UTF8Encoding(false));
                activeFile = FreeUpStateFile;
            }

            if (onLog != null) onLog("Apagando la hibernación (se volverá a activar al terminar)…");
            await RunProcessWithTimeoutAsync(SystemExe("powercfg.exe"), "/h off", 30000, onLog, ct);

            if (onLog != null) onLog("Borrando los puntos de restauración de C:…");
            await RunProcessWithTimeoutAsync(SystemExe("vssadmin.exe"), "delete shadows /for=C: /all /quiet", 120000, onLog, ct);

            long maxMb = await QueryShrinkMaxMbAsync(onLog, ct);
            if (onLog != null) onLog("Windows ahora puede quitarle " + maxMb + " MB a C:.");
            if (maxMb < 0 || maxMb >= neededMb) return false;

            string[] paging = ReadPagingFiles();
            List<string> keep = new List<string>();
            bool onC = false;
            foreach (string e in paging)
            {
                if (PagingEntryOnC(e)) onC = true;
                else if (!string.IsNullOrWhiteSpace(e)) keep.Add(e);
            }
            if (!onC) return false;

            if (onLog != null) onLog("Desactivando por un rato la memoria virtual de C: (se reactiva al terminar; requiere reiniciar)…");
            WritePagingFiles(keep.ToArray());
            string state = File.ReadAllText(activeFile).Replace("PagingFilesChanged=0", "PagingFilesChanged=1");
            File.WriteAllText(activeFile, state, new UTF8Encoding(false));
            return true;
        }

        private static void TryDeleteUnusedPagefile(Action<string> onLog)
        {
            try
            {
                string activeFile = ActiveFreeUpStateFile();
                if (activeFile == null || File.ReadAllText(activeFile).IndexOf("PagingFilesChanged=1", StringComparison.Ordinal) < 0) return;
                foreach (string e in ReadPagingFiles())
                    if (PagingEntryOnC(e)) return;
                const string pf = @"C:\pagefile.sys";
                if (!File.Exists(pf)) return;
                File.SetAttributes(pf, FileAttributes.Normal);
                File.Delete(pf);
                if (onLog != null) onLog("Se borró el pagefile.sys que ya no estaba en uso.");
            }
            catch (Exception ex)
            {
                if (onLog != null) onLog("No se pudo borrar pagefile.sys (" + ex.Message + "); se sigue igual.");
            }
        }

        public static async Task RestoreFreedUpSettingsAsync(Action<string> onLog)
        {
            string activeFile = ActiveFreeUpStateFile();
            if (activeFile == null) return;
            string hib = null, paging = null;
            bool hiberfilExisted = false;
            bool pagingChanged = false;
            foreach (string line in File.ReadAllLines(activeFile))
            {
                if (line.StartsWith("HibernateEnabled=")) hib = line.Substring(17);
                else if (line.StartsWith("PagingFiles=")) paging = line.Substring(12);
                else if (line == "PagingFilesChanged=1") pagingChanged = true;
                else if (line == "HiberfilExisted=1") hiberfilExisted = true;
            }

            if (pagingChanged && paging != null)
            {
                try
                {
                    WritePagingFiles(paging.Length == 0 ? new string[0] : paging.Split('|'));
                    if (onLog != null) onLog("Memoria virtual de C: restaurada (vuelve a funcionar desde el próximo arranque de Windows).");
                }
                catch (Exception ex)
                {
                    if (onLog != null) onLog("AVISO: no se pudo restaurar la memoria virtual: " + ex.Message + ". Actívala en Sistema → Configuración avanzada → Rendimiento → Memoria virtual.");
                    return;
                }
            }
            if (hib == "1" || (hib == "-1" && hiberfilExisted))
            {
                await RunProcessWithTimeoutAsync(SystemExe("powercfg.exe"), "/h on", 30000, onLog, CancellationToken.None);
                if (onLog != null) onLog("Hibernación reactivada.");
            }
            try { File.Delete(FreeUpStateFile); } catch { }
            try { File.Delete(LegacyFreeUpStateFile); } catch { }
        }

        public static async Task<bool> ScheduleResumeAfterLogonAsync(string isoPath, int reserveGb, Action<string> onLog)
        {
            string exe = typeof(IsoOps).Assembly.Location;
            string user = System.Security.Principal.WindowsIdentity.GetCurrent().Name;
            string args = "--mode=nousb --iso=\"" + isoPath + "\" --espacio=" + reserveGb + " --continuar";
            string xml =
                "<?xml version=\"1.0\" encoding=\"UTF-16\"?>\r\n" +
                "<Task version=\"1.2\" xmlns=\"http://schemas.microsoft.com/windows/2004/02/mit/task\">\r\n" +
                "  <RegistrationInfo><Description>Continúa la preparación de AnuraOS tras reiniciar. Se borra sola.</Description></RegistrationInfo>\r\n" +
                "  <Triggers><LogonTrigger><Enabled>true</Enabled><UserId>" + System.Security.SecurityElement.Escape(user) + "</UserId><Delay>PT5S</Delay></LogonTrigger></Triggers>\r\n" +
                "  <Principals><Principal id=\"Author\"><UserId>" + System.Security.SecurityElement.Escape(user) + "</UserId><LogonType>InteractiveToken</LogonType><RunLevel>HighestAvailable</RunLevel></Principal></Principals>\r\n" +
                "  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Enabled>true</Enabled></Settings>\r\n" +
                "  <Actions Context=\"Author\"><Exec><Command>" + System.Security.SecurityElement.Escape(exe) + "</Command><Arguments>" + System.Security.SecurityElement.Escape(args) + "</Arguments></Exec></Actions>\r\n" +
                "</Task>\r\n";
            string xmlPath = Path.Combine(Path.GetTempPath(), "anura-continuar.xml");
            File.WriteAllText(xmlPath, xml, Encoding.Unicode);
            try
            {
                ProcResult r = await RunProcessWithTimeoutAsync(SystemExe("schtasks.exe"), "/create /tn " + ResumeTaskName + " /xml \"" + xmlPath + "\" /f", 30000, onLog, CancellationToken.None);
                return !r.TimedOut && r.ExitCode == 0;
            }
            finally
            {
                try { File.Delete(xmlPath); } catch { }
            }
        }

        public static void RemoveResumeTask()
        {
            foreach (string name in new[] { ResumeTaskName, LegacyResumeTaskName })
            {
                try
                {
                    RunProcessWithTimeoutAsync(SystemExe("schtasks.exe"), "/delete /tn " + name + " /f", 15000, null, CancellationToken.None).Wait(16000);
                }
                catch { }
            }
        }

        public static string SystemExe(string name)
        {
            string sys = Environment.GetFolderPath(Environment.SpecialFolder.System);
            string full = Path.Combine(sys, name);
            return File.Exists(full) ? full : name;
        }

        private static Encoding ConsoleOemEncoding()
        {
            try { return Encoding.GetEncoding(System.Globalization.CultureInfo.CurrentCulture.TextInfo.OEMCodePage); }
            catch { return Encoding.Default; }
        }

        internal static long ParseShrinkQueryMaxMb(string diskpartOutput)
        {
            if (string.IsNullOrEmpty(diskpartOutput)) return -1;
            foreach (string raw in diskpartOutput.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
            {
                string line = raw.Trim();
                int colon = line.LastIndexOf(':');
                if (colon < 0 || line.StartsWith("DISKPART", StringComparison.OrdinalIgnoreCase)) continue;
                MatchCollection all = Regex.Matches(line.Substring(colon + 1), @"(\d[\d.,\u00A0]*)\s*(KB|MB|GB|TB|B)\b", RegexOptions.IgnoreCase);
                if (all.Count == 0) continue;
                Match m = all[all.Count - 1];
                string digits = Regex.Replace(m.Groups[1].Value, @"[^\d]", "");
                long n;
                if (!long.TryParse(digits, out n)) continue;
                switch (m.Groups[2].Value.ToUpperInvariant())
                {
                    case "B": return n / (1024 * 1024);
                    case "KB": return n / 1024;
                    case "MB": return n;
                    case "GB": return n * 1024;
                    default: return n * 1024 * 1024;
                }
            }
            return -1;
        }

        internal static void ParseTarListing(string tarOutput, out bool hasSfs, out bool hasKernel, out bool hasEfi, out long sfsSize)
        {
            hasSfs = false;
            hasKernel = false;
            hasEfi = false;
            sfsSize = 0;

            if (string.IsNullOrEmpty(tarOutput)) return;
            Regex sfsRx = new Regex(@"^\S+\s+\d+\s+\S+\s+\S+\s+(\d+)\s+.*(?:ranitax|anura)/x86_64/airootfs\.sfs\s*$", RegexOptions.IgnoreCase);
            Regex kernelRx = new Regex(@"(?:ranitax|anura)/boot/x86_64/vmlinuz-linux-cachyos\b", RegexOptions.IgnoreCase);

            string[] lines = tarOutput.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            foreach (string line in lines)
            {
                if (line.IndexOf("/x86_64/airootfs.sfs", StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    Match m = sfsRx.Match(line);
                    if (m.Success)
                    {
                        hasSfs = true;
                        long parsed;
                        if (long.TryParse(m.Groups[1].Value, out parsed))
                            sfsSize = parsed;
                    }
                }
                if (kernelRx.IsMatch(line))
                    hasKernel = true;
                if (line.IndexOf("EFI/BOOT/BOOTx64.EFI", StringComparison.OrdinalIgnoreCase) >= 0)
                    hasEfi = true;
            }
        }

        public static Task<ProcResult> RunProcessWithTimeoutAsync(
            string fileName,
            string arguments,
            int timeoutMs,
            Action<string> onLog,
            CancellationToken ct)
        {
            return Task.Factory.StartNew(delegate()
            {
                StringBuilder outSb = new StringBuilder();
                StringBuilder errSb = new StringBuilder();

                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = fileName,
                    Arguments = arguments,
                    UseShellExecute = false,
                    RedirectStandardInput = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true,
                    CreateNoWindow = true,
                    StandardOutputEncoding = ConsoleOemEncoding(),
                    StandardErrorEncoding = ConsoleOemEncoding()
                };

                using (Process proc = new Process())
                {
                    proc.StartInfo = psi;
                    proc.OutputDataReceived += delegate(object s, DataReceivedEventArgs e)
                    {
                        if (e.Data == null) return;
                        lock (outSb) { outSb.AppendLine(e.Data); }
                        if (onLog != null && e.Data.Trim().Length > 0) onLog(e.Data);
                    };
                    proc.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
                    {
                        if (e.Data == null) return;
                        lock (errSb) { errSb.AppendLine(e.Data); }
                        if (onLog != null && e.Data.Trim().Length > 0) onLog(e.Data);
                    };

                    proc.Start();
                    try { proc.StandardInput.Close(); } catch { }
                    proc.BeginOutputReadLine();
                    proc.BeginErrorReadLine();

                    int waited = 0;
                    const int slice = 200;
                    while (!proc.WaitForExit(slice))
                    {
                        waited += slice;
                        if (ct.IsCancellationRequested || waited >= timeoutMs)
                        {
                            try { proc.Kill(); } catch { }
                            proc.WaitForExit(1500);
                            return new ProcResult
                            {
                                ExitCode = -1,
                                StdOut = outSb.ToString(),
                                StdErr = errSb.ToString(),
                                TimedOut = !ct.IsCancellationRequested
                            };
                        }
                    }

                    proc.WaitForExit();
                    return new ProcResult
                    {
                        ExitCode = proc.ExitCode,
                        StdOut = outSb.ToString(),
                        StdErr = errSb.ToString(),
                        TimedOut = false
                    };
                }
            }, ct);
        }

        public static Task<string> ComputeSha256Async(string isoPath, Action<double> onProgress, CancellationToken ct)
        {
            return Task.Factory.StartNew(delegate()
            {
                byte[] buffer = new byte[4 * 1024 * 1024];
                using (SHA256 sha = SHA256.Create())
                using (FileStream fs = new FileStream(isoPath, FileMode.Open, FileAccess.Read, FileShare.Read, buffer.Length))
                {
                    long total = fs.Length;
                    long done = 0;
                    int read;
                    while ((read = fs.Read(buffer, 0, buffer.Length)) > 0)
                    {
                        ct.ThrowIfCancellationRequested();
                        sha.TransformBlock(buffer, 0, read, null, 0);
                        done += read;
                        if (onProgress != null && total > 0)
                            onProgress((double)done * 100.0 / total);
                    }
                    sha.TransformFinalBlock(new byte[0], 0, 0);
                    StringBuilder hex = new StringBuilder(64);
                    foreach (byte b in sha.Hash)
                        hex.Append(b.ToString("x2"));
                    return hex.ToString();
                }
            }, ct);
        }

        public static async Task<string> ValidateIsoAsync(string isoPath, Action<string> onLog, CancellationToken ct)
        {
            if (string.IsNullOrEmpty(isoPath) || !File.Exists(isoPath))
                return "El archivo ISO no existe.";

            string tarExe = SystemExe("tar.exe");
            ProcResult res = await RunProcessWithTimeoutAsync(tarExe, "-tvf \"" + isoPath + "\"", 20000, null, ct);
            if (res.TimedOut)
                return "La verificación de la ISO superó el tiempo límite.";
            if (res.ExitCode != 0)
                return "No se pudo leer la ISO con tar.exe (archivo dañado o formato incompatible).";

            bool hasSfs;
            bool hasKernel;
            bool hasEfi;
            long sfsSize;
            ParseTarListing(res.StdOut, out hasSfs, out hasKernel, out hasEfi, out sfsSize);

            if (!hasSfs || !hasKernel || !hasEfi)
                return "Esta ISO no contiene la estructura válida de AnuraOS (faltan airootfs.sfs, kernel o BOOTx64.EFI).";
            if (sfsSize == 0)
                return "No se pudo leer el tamaño de airootfs.sfs dentro de la ISO (archivo dañado o formato incompatible).";
            if (sfsSize >= 4294967295L)
                return "El archivo airootfs.sfs supera 4 GiB y no cabe en FAT32; usa el modo de pendrive USB.";

            if (onLog != null)
            {
                double sfsGb = sfsSize / (1024.0 * 1024.0 * 1024.0);
                onLog(string.Format("ISO válida de AnuraOS (airootfs.sfs: {0:0.00} GiB, compatible con FAT32).", sfsGb));
            }
            return "";
        }

        public static bool IsIsoOnUsb(string isoPath, UsbDriveInfo usb)
        {
            if (usb == null || string.IsNullOrEmpty(isoPath) || string.IsNullOrEmpty(usb.DriveLetters)) return false;
            try
            {
                string root = Path.GetPathRoot(Path.GetFullPath(isoPath));
                if (string.IsNullOrEmpty(root) || root.Length < 2 || root[1] != ':') return false;
                string letter = char.ToUpperInvariant(root[0]) + ":";
                foreach (string part in usb.DriveLetters.Split(','))
                    if (string.Equals(part.Trim(), letter, StringComparison.OrdinalIgnoreCase)) return true;
            }
            catch { }
            return false;
        }

        public static string FindExistingTempPartition(out string label)
        {
            label = null;
            foreach (string candidate in new[] { TempLabel, LegacyTempLabel })
            {
                string letter = FindVolumeByLabel(candidate);
                if (!string.IsNullOrEmpty(letter))
                {
                    label = candidate;
                    return letter;
                }
            }
            return null;
        }

        private static string FindVolumeByLabel(string label)
        {
            try
            {
                foreach (DriveInfo d in DriveInfo.GetDrives())
                {
                    if (d.IsReady && string.Equals(d.VolumeLabel, label, StringComparison.OrdinalIgnoreCase))
                        return d.Name.Substring(0, 1).ToUpperInvariant();
                }
            }
            catch { }
            return null;
        }

        // «Acceso controlado a carpetas» de Windows (antiransomware) impide que un programa que no conoce escriba en
        // un disco, aunque sea administrador. Valores: 1 = bloquea, 3 = bloquea solo la escritura directa en discos.
        private static bool ControlledFolderAccessBlocks()
        {
            string[] keys = {
                @"SOFTWARE\Policies\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access",
                @"SOFTWARE\Microsoft\Windows Defender\Windows Defender Exploit Guard\Controlled Folder Access" };
            foreach (string key in keys)
            {
                try
                {
                    using (RegistryKey k = Registry.LocalMachine.OpenSubKey(key))
                    {
                        object v = k == null ? null : k.GetValue("EnableControlledFolderAccess");
                        if (v is int) return (int)v == 1 || (int)v == 3;
                    }
                }
                catch { }
            }
            return false;
        }

        private static Exception UsbAccessDenied(long written, Exception inner, Action<string> onLog)
        {
            string state = written == 0 ? " No se grabó nada." : " El pendrive quedó incompleto.";
            if (!ControlledFolderAccessBlocks())
                return new InvalidOperationException("Windows no dejó escribir en el pendrive. Cierra los programas que lo usen, revisa tu antivirus y vuelve a intentarlo." + state, inner);
            if (onLog != null)
            {
                onLog("El «Acceso controlado a carpetas» de Windows bloqueó la grabación. Para permitir solo este programa:");
                onLog("  1. Abre Seguridad de Windows › Protección antivirus y contra amenazas › Historial de protección.");
                onLog("  2. Abre el aviso de Instalar-AnuraOS.exe y pulsa «Permitir en dispositivo».");
                onLog("  3. Desconecta y vuelve a conectar el pendrive, y graba otra vez.");
            }
            return new InvalidOperationException("Seguridad de Windows bloqueó la escritura en el pendrive. Permite este programa y vuelve a intentarlo: los pasos están en el registro." + state, inner);
        }

        public static Task WriteIsoToUsbAsync(
            string isoPath,
            UsbDriveInfo usb,
            Action<double, string> onProgress,
            Action<string> onLog,
            CancellationToken ct)
        {
            return Task.Factory.StartNew(delegate()
            {
                if (!NativeWin32.IsAdministrator())
                    throw new InvalidOperationException("Se requieren permisos de administrador para escribir el pendrive.");

                FileInfo fi = new FileInfo(isoPath);
                if (!fi.Exists)
                    throw new FileNotFoundException("No se encontró la ISO.", isoPath);
                if ((ulong)fi.Length > usb.SizeBytes)
                    throw new InvalidOperationException("La ISO es más grande que el pendrive seleccionado.");
                if (IsIsoOnUsb(isoPath, usb))
                    throw new InvalidOperationException("La ISO está guardada en el mismo pendrive que se va a borrar. Cópiala primero a tu PC.");

                // Windows reutiliza el número de disco: si cambiaron el pendrive después de elegirlo, ese número puede ser
                // ahora un disco externo. Se comprueba que siga siendo el mismo justo antes de escribir.
                UsbDriveInfo now = NativeWin32.EnumerateUsbDrives().Find(delegate(UsbDriveInfo u) { return u.DiskNumber == usb.DiskNumber; });
                if (now == null || now.FriendlyName != usb.FriendlyName || now.SizeBytes != usb.SizeBytes)
                    throw new InvalidOperationException("El pendrive que elegiste ya no está o cambió. Pulsa «Actualizar», elígelo de nuevo y vuelve a intentarlo. No se borró nada.");
                usb = now;
                if (IsIsoOnUsb(isoPath, usb))
                    throw new InvalidOperationException("La ISO está guardada en el mismo pendrive que se va a borrar. Cópiala primero a tu PC.");

                List<SafeFileHandle> lockedVolumes = new List<SafeFileHandle>();
                try
                {
                    if (!string.IsNullOrEmpty(usb.DriveLetters))
                    {
                        foreach (string part in usb.DriveLetters.Split(','))
                        {
                            string l = part.Trim().Replace(":", "");
                            if (l.Length == 1)
                            {
                                if (onLog != null) onLog("Desmontando volumen " + l + ": para escritura directa…");
                                SafeFileHandle vh = NativeWin32.LockAndDismountVolume(l);
                                if (vh != null) lockedVolumes.Add(vh);
                            }
                        }
                    }

                    using (SafeFileHandle diskHandle = NativeWin32.OpenPhysicalDiskForWrite(usb.DiskNumber))
                    {
                        if (diskHandle.IsInvalid)
                        {
                            int openErr = Marshal.GetLastWin32Error();
                            if (openErr == 5) throw UsbAccessDenied(0, null, onLog);
                            throw new Win32Exception(openErr, "No se pudo abrir el dispositivo USB para escritura.");
                        }

                        const int chunkSize = 1024 * 1024;
                        byte[] buf = new byte[chunkSize];
                        long total = fi.Length;
                        long written = 0;
                        Stopwatch sw = Stopwatch.StartNew();

                        using (FileStream src = new FileStream(isoPath, FileMode.Open, FileAccess.Read, FileShare.Read, chunkSize))
                        using (FileStream dst = new FileStream(diskHandle, FileAccess.Write, chunkSize, false))
                        {
                            int read;
                            while ((read = src.Read(buf, 0, chunkSize)) > 0)
                            {
                                ct.ThrowIfCancellationRequested();
                                int toWrite = read;
                                if ((toWrite % 512) != 0)
                                {
                                    int padded = ((toWrite + 511) / 512) * 512;
                                    Array.Clear(buf, toWrite, padded - toWrite);
                                    toWrite = padded;
                                }
                                try { dst.Write(buf, 0, toWrite); }
                                catch (UnauthorizedAccessException ex) { throw UsbAccessDenied(written, ex, onLog); }
                                written += read;
                                if (onProgress != null && total > 0)
                                {
                                    double pct = (double)written * 100.0 / total;
                                    double mbps = sw.Elapsed.TotalSeconds > 0.2 ? (written / (1024.0 * 1024.0)) / sw.Elapsed.TotalSeconds : 0;
                                    onProgress(pct, string.Format("Grabando USB… {0:0.0} % ({1:0.0} MB/s)", pct, mbps));
                                }
                            }
                            dst.Flush();
                        }
                    }
                    if (onLog != null) onLog("USB grabado y vaciado a disco correctamente.");
                }
                finally
                {
                    foreach (SafeFileHandle h in lockedVolumes)
                    {
                        try { h.Dispose(); } catch { }
                    }
                }
            }, ct);
        }

        private static string FindFreeDriveLetter()
        {
            HashSet<char> used = new HashSet<char>();
            foreach (DriveInfo d in DriveInfo.GetDrives())
            {
                if (!string.IsNullOrEmpty(d.Name))
                    used.Add(char.ToUpperInvariant(d.Name[0]));
            }
            for (char c = 'R'; c <= 'Z'; c++)
            {
                if (!used.Contains(c)) return c.ToString();
            }
            for (char c = 'M'; c >= 'E'; c--)
            {
                if (!used.Contains(c)) return c.ToString();
            }
            throw new InvalidOperationException("No hay ninguna letra de unidad libre para crear la partición temporal.");
        }

        public static async Task<string> PrepareNoUsbBootAsync(
            string isoPath,
            long reserveMb,
            bool disableFastStartup,
            Action<string> onStep,
            Action<double> onProgress,
            Action<string> onLog,
            CancellationToken ct)
        {
            if (!NativeWin32.IsAdministrator())
                throw new InvalidOperationException("Se requieren permisos de administrador.");
            if (NativeWin32.ReadSecureBootEnabled() == true)
                throw new InvalidOperationException("Secure Boot está activo. Desactívalo en BIOS/UEFI antes de preparar el arranque sin USB (de lo contrario el equipo volverá a Windows sin abrir el instalador).");

            string existingLabel;
            string existing = FindExistingTempPartition(out existingLabel);
            if (existing != null)
                throw new InvalidOperationException("Ya existe la partición " + existingLabel + " en " + existing + ":. Reinicia para instalar o límpiala antes de prepararla de nuevo.");

            if (onStep != null) onStep("Verificando compatibilidad de la ISO…");
            if (onProgress != null) onProgress(5);
            string err = await ValidateIsoAsync(isoPath, onLog, ct);
            if (!string.IsNullOrEmpty(err))
                throw new InvalidOperationException(err);

            string letter = FindFreeDriveLetter();
            if (onStep != null) onStep("Reduciendo C: y creando partición temporal FAT32…");
            if (onProgress != null) onProgress(15);

            TryDeleteUnusedPagefile(onLog);

            if (onStep != null) onStep("Consultando cuánto espacio puede liberar Windows en C:…");
            long maxMb = await QueryShrinkMaxMbAsync(onLog, ct);
            if (maxMb >= 0 && maxMb < NeededShrinkMb(reserveMb))
                throw new ShrinkSpaceException(maxMb, CDriveFreeMb(), NeededShrinkMb(reserveMb));
            if (onStep != null) onStep("Reduciendo C: y creando partición temporal FAT32…");

            // desde aquí y hasta tener la partición no se corta a medias: cancelar entre los dos pasos dejaba C: más chico
            // y sin devolver el espacio. La cancelación se atiende al copiar, que sí sabe deshacer.
            ct.ThrowIfCancellationRequested();
            await CreateTempPartitionAsync("C", letter, reserveMb, onLog);

            Exception failure = null;
            string guid = null;
            try
            {
                if (onStep != null) onStep("Copiando AnuraOS en " + letter + ":\\…");
                if (onProgress != null) onProgress(40);

                // una hora de margen: con un disco duro lento 3,5 GB pasan de los 10 minutos, y siempre se puede cancelar
                Task<ProcResult> copy = RunProcessWithTimeoutAsync(
                    SystemExe("tar.exe"),
                    "-xf \"" + isoPath + "\" -C " + letter + ":\\",
                    3600000,
                    onLog,
                    ct);
                // tar no informa avance: se mide lo que ya ocupa la partición (del 40 al 80 % de la barra)
                long isoBytes = new FileInfo(isoPath).Length;
                while (await Task.WhenAny(copy, Task.Delay(1000)) != copy)
                {
                    double done = CopiedFraction(letter, isoBytes);
                    if (done < 0) continue;
                    if (onProgress != null) onProgress(40 + 39 * done);
                    if (onStep != null) onStep(string.Format("Copiando AnuraOS en {0}:\\… {1:0.0} de {2:0.0} GB", letter, done * isoBytes / 1073741824.0, isoBytes / 1073741824.0));
                }
                ProcResult tarRes = await copy;
                if (tarRes.TimedOut || tarRes.ExitCode != 0)
                    throw new InvalidOperationException("Falló la extracción de la ISO en " + letter + ":\\ (código " + tarRes.ExitCode + ").");

                if (onStep != null) onStep("Configurando entradas de arranque UEFI…");
                if (onProgress != null) onProgress(80);

                PatchBootEntries(letter, onLog);

                if (disableFastStartup)
                {
                    try
                    {
                        object origObj = Registry.GetValue(PowerRegPath, HiberbootValueName, null);
                        File.WriteAllText(letter + @":\" + HiberbootBackupFile, (origObj is int) ? ((int)origObj).ToString() : "none", Encoding.ASCII);

                        if (!(origObj is int) || (int)origObj != 0)
                        {
                            Registry.SetValue(PowerRegPath, HiberbootValueName, 0, RegistryValueKind.DWord);
                            if (onLog != null) onLog("Inicio rápido de Windows desactivado (valor original guardado para restaurar al limpiar).");
                        }
                        else
                        {
                            if (onLog != null) onLog("Inicio rápido de Windows ya estaba desactivado.");
                        }
                    }
                    catch { }
                }

                guid = await RegisterOneTimeUefiBootAsync(letter, onLog, ct);
            }
            catch (Exception ex)
            {
                failure = ex;
            }

            if (failure != null)
            {
                if (onLog != null) onLog("Deshaciendo cambios: borrando " + TempLabel + " y devolviendo el espacio a C:…");
                try { await CleanNoUsbBootAsync(letter, onLog, CancellationToken.None); }
                catch (Exception cleanEx) { if (onLog != null) onLog("No se pudo deshacer por completo: " + cleanEx.Message); }
                System.Runtime.ExceptionServices.ExceptionDispatchInfo.Capture(failure).Throw();
            }

            if (onProgress != null) onProgress(100);
            if (onStep != null) onStep("¡Listo para reiniciar e instalar AnuraOS!");
            return guid;
        }

        // Reduce el volumen y crea ANURABOOT justo a continuación. Con reserveMb > 0 lo reservado queda sin asignar detrás de
        // ANURABOOT: ahí se instala AnuraOS, y al limpiar C: recupera lo contiguo sin tocar lo instalado.
        internal static async Task CreateTempPartitionAsync(string volume, string letter, long reserveMb, Action<string> onLog)
        {
            ulong beforeTotal;
            bool hasBefore = NativeWin32.TryGetDriveTotalBytes(volume, out beforeTotal);
            long shrinkMb = reserveMb + TempPartitionMb;
            ProcResult shrinkRes = await RunDiskpartAsync("anura-shrink.txt", new[]
            {
                "select volume " + volume,
                // con espacio reservado se quita todo o nada: a medias, AnuraOS no cabría
                "shrink desired=" + shrinkMb + " minimum=" + (reserveMb > 0 ? shrinkMb : RequiredShrinkMb),
                "exit"
            }, 180000, onLog, CancellationToken.None);
            if (shrinkRes.TimedOut || shrinkRes.ExitCode != 0)
                throw new InvalidOperationException(
                    "No se pudo reducir espacio en C: (diskpart código " + shrinkRes.ExitCode + "). " +
                    "Si tu disco está muy fragmentado o bloqueado, usa el modo «Grabar en pendrive USB».");

            ulong afterTotal;
            bool hasAfter = NativeWin32.TryGetDriveTotalBytes(volume, out afterTotal);
            long shrunkMb = (hasBefore && hasAfter && beforeTotal > afterTotal) ? (long)((beforeTotal - afterTotal) / (1024UL * 1024UL)) : 0;

            string createCmd = "create partition primary";
            if (shrunkMb >= 5000)
                createCmd += " size=" + Math.Min(shrunkMb - 8, TempPartitionMb);
            else if (reserveMb > 0)
                createCmd += " size=" + (TempPartitionMb - 8);
            // pegada a C:, también si el disco ya tenía otro hueco antes: si no, al limpiar no se podría devolver
            long endKb = NativeWin32.VolumeEndKb(volume);
            if (endKb > 0 && shrunkMb >= 5000) createCmd += " offset=" + ((endKb + 1023) / 1024 * 1024);
            if (onLog != null)
                onLog("Espacio liberado en C: " + shrunkMb + " MB" + (reserveMb > 0 ? " (" + reserveMb + " MB quedan sin asignar para AnuraOS)." : "."));

            ProcResult dpRes = await RunDiskpartAsync("anura-mkboot.txt", new[]
            {
                "select volume " + volume,
                createCmd,
                "format fs=fat32 quick label=" + TempLabel,
                "assign letter=" + letter,
                "exit"
            }, 90000, onLog, CancellationToken.None);
            if (!dpRes.TimedOut && dpRes.ExitCode == 0 && Directory.Exists(letter + ":\\")) return;

            string returned = "El espacio reducido de C: se devolvió. ";
            try
            {
                if (IsTempVolume(letter))
                    await DeleteTempPartitionAsync(volume, letter, onLog, CancellationToken.None);
                else
                {
                    ProcResult ext = await RunDiskpartAsync("anura-revert-extend.txt", new[] { "select volume " + volume, "extend", "exit" }, 60000, onLog, CancellationToken.None);
                    if (ext.TimedOut || ext.ExitCode != 0) throw new InvalidOperationException("extend: código " + ext.ExitCode);
                }
            }
            catch (Exception ex)
            {
                if (onLog != null) onLog("No se pudo devolver el espacio: " + ex.Message);
                returned = "El espacio quitado a C: quedó fuera: para devolverlo abre Administración de discos (diskmgmt.msc), borra la partición nueva de 5,5 GB que esté junto a C: (si la ves) y haz clic derecho en C: → «Extender volumen». Tus datos están intactos. ";
            }
            throw new InvalidOperationException(
                "No se pudo crear o formatear la partición temporal en C: (diskpart código " + dpRes.ExitCode + "). " +
                "Puede que tu disco esté muy fragmentado o bloqueado, o que sea un disco MBR que ya tiene sus 4 particiones primarias " +
                "(en ese caso no se puede crear una más). " + returned + "Usa el modo «Grabar en pendrive USB».");
        }

        private static bool IsTempVolume(string letter)
        {
            string label = "";
            try { label = new DriveInfo(letter).VolumeLabel; } catch { }
            return string.Equals(label, TempLabel, StringComparison.OrdinalIgnoreCase) || string.Equals(label, LegacyTempLabel, StringComparison.OrdinalIgnoreCase);
        }

        internal static async Task DeleteTempPartitionAsync(string volume, string tempLetter, Action<string> onLog, CancellationToken ct)
        {
            // nunca se borra una partición que no lleve nuestra etiqueta: la letra pudo pasar a otra unidad
            if (!IsTempVolume(tempLetter) || string.Equals(volume, tempLetter, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("La unidad " + tempLetter + ": no es la partición temporal de AnuraOS. No se borró nada: cierra y vuelve a abrir el asistente.");
            ulong beforeC;
            bool hasBefore = NativeWin32.TryGetDriveTotalBytes(volume, out beforeC);
            ProcResult res = await RunDiskpartAsync("anura-rmboot.txt", new[]
            {
                "select volume " + tempLetter,
                "delete partition override",
                "select volume " + volume,
                "extend",
                "exit"
            }, 60000, onLog, ct);
            if (res.TimedOut || res.ExitCode != 0)
                throw new InvalidOperationException(
                    "No se pudo eliminar la partición temporal por completo (código " + res.ExitCode + "). " +
                    "Abre Administración de discos (diskmgmt.msc): si ves " + TempLabel + " o " + LegacyTempLabel + ", bórrala, y si queda espacio sin asignar junto a C:, " +
                    "haz clic derecho en C: → «Extender volumen». Tus datos de C: están intactos.");

            ulong afterC;
            if (!hasBefore || !NativeWin32.TryGetDriveTotalBytes(volume, out afterC)) return;
            long grewMb = afterC > beforeC ? (long)((afterC - beforeC) / (1024UL * 1024UL)) : 0;
            if (grewMb < 1024)
                throw new InvalidOperationException(
                    "Se eliminó la partición temporal, pero Windows no pudo devolver su espacio a C: automáticamente " +
                    "(había quedado en una zona del disco no contigua a C:). El espacio liberado quedó SIN ASIGNAR y tus datos de C: están intactos. " +
                    "Para recuperarlo: abre Administración de discos (diskmgmt.msc), clic derecho en C: → «Extender volumen» y toma todo el espacio sin asignar.");
            if (onLog != null) onLog("Espacio devuelto a C: correctamente (" + grewMb + " MB).");
        }

        private static async Task<ProcResult> RunDiskpartAsync(string file, string[] lines, int timeoutMs, Action<string> onLog, CancellationToken ct)
        {
            string script = Path.Combine(Path.GetTempPath(), file);
            File.WriteAllText(script, string.Join("\r\n", lines), Encoding.ASCII);
            try { return await RunProcessWithTimeoutAsync(SystemExe("diskpart.exe"), "/s \"" + script + "\"", timeoutMs, onLog, ct); }
            finally { try { File.Delete(script); } catch { } }
        }

        internal static int PatchBootEntriesInDir(string rootDir, Action<string> onLog)
        {
            string efi = Path.Combine(rootDir, @"EFI\BOOT\BOOTx64.EFI");
            string sfsRanitax = Path.Combine(rootDir, @"ranitax\x86_64\airootfs.sfs");
            string sfsAnura = Path.Combine(rootDir, @"anura\x86_64\airootfs.sfs");
            if (!File.Exists(efi) || (!File.Exists(sfsRanitax) && !File.Exists(sfsAnura)))
                throw new InvalidOperationException("Faltan archivos de arranque tras extraer la ISO en " + rootDir + ".");

            string entriesDir = Path.Combine(rootDir, @"loader\entries");
            int patchedCount = 0;
            if (Directory.Exists(entriesDir))
            {
                foreach (string conf in Directory.GetFiles(entriesDir, "*.conf"))
                {
                    string txt = File.ReadAllText(conf, Encoding.UTF8);
                    string patched = Regex.Replace(txt, @"archisosearchuuid=\S+", "archisolabel=" + TempLabel);
                    if (patched != txt)
                    {
                        File.WriteAllText(conf, patched, new UTF8Encoding(false));
                        patchedCount++;
                        if (onLog != null) onLog("Ajustado " + Path.GetFileName(conf) + " -> archisolabel=" + TempLabel);
                    }
                }
            }

            if (patchedCount == 0)
                throw new InvalidOperationException("No se encontró ninguna entrada UEFI con archisosearchuuid en loader\\entries. No se pudo adaptar el arranque a " + TempLabel + ".");

            return patchedCount;
        }

        internal static void PatchBootEntries(string letter, Action<string> onLog)
        {
            PatchBootEntriesInDir(letter + @":\", onLog);
        }

        private static async Task<string> RegisterOneTimeUefiBootAsync(string letter, Action<string> onLog, CancellationToken ct)
        {
            string bcd = SystemExe("bcdedit.exe");
            ProcResult copy = await RunProcessWithTimeoutAsync(bcd, "/copy {bootmgr} /d \"Instalar AnuraOS\"", 15000, onLog, ct);
            if (copy.ExitCode != 0)
                throw new InvalidOperationException("No se pudo crear la entrada UEFI temporal con bcdedit.");

            Match m = Regex.Match(copy.StdOut, @"\{[0-9a-fA-F\-]{36}\}");
            if (!m.Success)
                throw new InvalidOperationException("bcdedit no devolvió el identificador GUID de arranque.");

            string guid = m.Value;
            File.WriteAllText(letter + @":\" + BcdGuidFile, guid, Encoding.ASCII);
            ProcResult dev = await RunProcessWithTimeoutAsync(bcd, "/set " + guid + " device partition=" + letter + ":", 10000, onLog, ct);
            ProcResult path = await RunProcessWithTimeoutAsync(bcd, "/set " + guid + @" path \EFI\BOOT\BOOTx64.EFI", 10000, onLog, ct);
            if (dev.ExitCode != 0 || path.ExitCode != 0)
                throw new InvalidOperationException("No se pudo configurar la entrada UEFI temporal con bcdedit.");
            ProcResult seq = await RunProcessWithTimeoutAsync(bcd, "/set {fwbootmgr} bootsequence " + guid, 10000, onLog, ct);
            if (seq.ExitCode != 0)
                throw new InvalidOperationException("No se pudo programar el próximo arranque UEFI (bootsequence).");

            if (onLog != null) onLog("Entrada UEFI única programada: " + guid);
            return guid;
        }

        public static async Task CleanNoUsbBootAsync(string tempDriveLetter, Action<string> onLog, CancellationToken ct)
        {
            if (!NativeWin32.IsAdministrator())
                throw new InvalidOperationException("Se requieren permisos de administrador para limpiar la partición temporal.");

            string bcd = SystemExe("bcdedit.exe");
            if (!string.IsNullOrEmpty(tempDriveLetter))
            {
                // la letra se anotó antes y pudo pasar a otra unidad: solo se borra la que tiene nuestra etiqueta
                string volLabel = "";
                try { volLabel = new DriveInfo(tempDriveLetter).VolumeLabel; } catch { }
                if (tempDriveLetter.StartsWith("C", StringComparison.OrdinalIgnoreCase) ||
                    (!string.Equals(volLabel, TempLabel, StringComparison.OrdinalIgnoreCase) && !string.Equals(volLabel, LegacyTempLabel, StringComparison.OrdinalIgnoreCase)))
                    throw new InvalidOperationException("La unidad " + tempDriveLetter + ": no es la partición temporal de AnuraOS. No se borró nada: cierra y vuelve a abrir el asistente.");

                foreach (string gf in new[] { BcdGuidFile, LegacyBcdGuidFile })
                {
                    string guidFile = tempDriveLetter + @":\" + gf;
                    if (File.Exists(guidFile))
                    {
                        string guid = File.ReadAllText(guidFile, Encoding.ASCII).Trim();
                        if (Regex.IsMatch(guid, @"^\{[0-9a-fA-F\-]{36}\}$"))
                            await RunProcessWithTimeoutAsync(bcd, "/delete " + guid, 10000, onLog, ct);
                    }
                }

                foreach (string hf in new[] { HiberbootBackupFile, LegacyHiberbootBackupFile })
                {
                    string hiberFile = tempDriveLetter + @":\" + hf;
                    if (!File.Exists(hiberFile)) continue;
                    try
                    {
                        int origVal;
                        string saved = File.ReadAllText(hiberFile, Encoding.ASCII).Trim();
                        if (saved == "none")
                        {
                            using (RegistryKey k = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Session Manager\Power", true))
                            {
                                if (k != null) k.DeleteValue(HiberbootValueName, false);
                            }
                            if (onLog != null) onLog("Inicio rápido de Windows restaurado a su valor original (sin definir).");
                        }
                        else if (int.TryParse(saved, out origVal) && (origVal == 0 || origVal == 1))
                        {
                            Registry.SetValue(PowerRegPath, HiberbootValueName, origVal, RegistryValueKind.DWord);
                            if (onLog != null)
                                onLog("Inicio rápido de Windows restaurado a su valor original (" + (origVal == 1 ? "Activo" : "Apagado") + ").");
                        }
                        break;
                    }
                    catch { }
                }

                await DeleteTempPartitionAsync("C", tempDriveLetter, onLog, ct);
            }
        }
    }
}
