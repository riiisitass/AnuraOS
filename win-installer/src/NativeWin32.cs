using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;

namespace AnuraInstaller
{
    public sealed class UsbDriveInfo
    {
        public int DiskNumber;
        public string FriendlyName;
        public ulong SizeBytes;
        public string DriveLetters;
        public string DevicePath;

        public string DisplayText
        {
            get
            {
                double gb = SizeBytes / (1024.0 * 1024.0 * 1024.0);
                string letters = string.IsNullOrEmpty(DriveLetters) ? "sin letra" : DriveLetters;
                return string.Format("Disco {0}: {1} ({2:0.0} GB · {3})", DiskNumber, FriendlyName, gb, letters);
            }
        }
    }

    public sealed class PcDiagnostics
    {
        public bool Is64Bit;
        public double RamGb;
        public double CDriveFreeGb;
        public double CDriveTotalGb;
        public string FirmwareType;
        public bool? SecureBootEnabled;
        public string BitLockerState;
        public bool FastStartupEnabled;
        public bool HasTempPartition;
        public string TempDriveLetter;
        public string TempPartitionLabel;
        public long CheckDurationMs;
        public List<UsbDriveInfo> UsbDrives = new List<UsbDriveInfo>();
        public List<string> Warnings = new List<string>();
    }

    public static class NativeWin32
    {
        private const uint GENERIC_READ = 0x80000000;
        private const uint GENERIC_WRITE = 0x40000000;
        private const uint FILE_SHARE_READ = 0x00000001;
        private const uint FILE_SHARE_WRITE = 0x00000002;
        private const uint OPEN_EXISTING = 3;
        private const uint FILE_FLAG_NO_BUFFERING = 0x20000000;
        private const uint FILE_FLAG_WRITE_THROUGH = 0x80000000;

        private const uint IOCTL_STORAGE_GET_DEVICE_NUMBER = 0x002D1080;
        private const uint IOCTL_STORAGE_QUERY_PROPERTY = 0x002D1400;
        private const uint IOCTL_DISK_GET_DRIVE_LAYOUT_EX = 0x00070050;
        private const uint IOCTL_DISK_GET_LENGTH_INFO = 0x0007405C;
        public const uint FSCTL_LOCK_VOLUME = 0x00090018;
        public const uint FSCTL_DISMOUNT_VOLUME = 0x00090020;

        private const int DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
        private const int DWMWA_WINDOW_CORNER_PREFERENCE = 33;
        private const int DWMWA_BORDER_COLOR = 34;
        private const int DWMWA_CAPTION_COLOR = 35;

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
        private struct MEMORYSTATUSEX
        {
            public uint dwLength;
            public uint dwMemoryLoad;
            public ulong ullTotalPhys;
            public ulong ullAvailPhys;
            public ulong ullTotalPageFile;
            public ulong ullAvailPageFile;
            public ulong ullTotalVirtual;
            public ulong ullAvailVirtual;
            public ulong ullAvailExtendedVirtual;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct STORAGE_DEVICE_NUMBER
        {
            public uint DeviceType;
            public uint DeviceNumber;
            public uint PartitionNumber;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct STORAGE_PROPERTY_QUERY
        {
            public uint PropertyId;
            public uint QueryType;
            public uint AdditionalParameters;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct STORAGE_DEVICE_DESCRIPTOR_HEADER
        {
            public uint Version;
            public uint Size;
            public byte DeviceType;
            public byte DeviceTypeModifier;
            public byte RemovableMedia;
            public byte CommandQueueing;
            public uint VendorIdOffset;
            public uint ProductIdOffset;
            public uint ProductRevisionOffset;
            public uint SerialNumberOffset;
            public uint BusType;
            public uint RawPropertiesLength;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetDiskFreeSpaceExW(
            string lpDirectoryName,
            out ulong lpFreeBytesAvailable,
            out ulong lpTotalNumberOfBytes,
            out ulong lpTotalNumberOfFreeBytes);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetFirmwareType(out int firmwareType);

        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        public static extern SafeFileHandle CreateFileW(
            string lpFileName,
            uint dwDesiredAccess,
            uint dwShareMode,
            IntPtr lpSecurityAttributes,
            uint dwCreationDisposition,
            uint dwFlagsAndAttributes,
            IntPtr hTemplateFile);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool DeviceIoControl(
            SafeFileHandle hDevice,
            uint dwIoControlCode,
            IntPtr lpInBuffer,
            uint nInBufferSize,
            IntPtr lpOutBuffer,
            uint nOutBufferSize,
            out uint lpBytesReturned,
            IntPtr lpOverlapped);

        [DllImport("dwmapi.dll", PreserveSig = true)]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        [DllImport("kernel32.dll", SetLastError = true)]
        public static extern bool AttachConsole(int dwProcessId);

        public static void ApplyDarkTitleBar(IntPtr hwnd)
        {
            if (hwnd == IntPtr.Zero) return;
            try
            {
                int dark = 1;
                DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, ref dark, sizeof(int));
            }
            catch { }
            try
            {
                int captionColor = 0x001B130F; // COLORREF BGR for #0F131B
                DwmSetWindowAttribute(hwnd, DWMWA_CAPTION_COLOR, ref captionColor, sizeof(int));
            }
            catch { }
            try
            {
                int borderColor = 0x00261C17; // COLORREF BGR for #171C26
                DwmSetWindowAttribute(hwnd, DWMWA_BORDER_COLOR, ref borderColor, sizeof(int));
            }
            catch { }
            try
            {
                int roundPref = 2; // DWMWCP_ROUND (Windows 11)
                DwmSetWindowAttribute(hwnd, DWMWA_WINDOW_CORNER_PREFERENCE, ref roundPref, sizeof(int));
            }
            catch { }
        }

        public static bool IsAdministrator()
        {
            try
            {
                WindowsIdentity id = WindowsIdentity.GetCurrent();
                WindowsPrincipal principal = new WindowsPrincipal(id);
                return principal.IsInRole(WindowsBuiltInRole.Administrator);
            }
            catch
            {
                return false;
            }
        }

        public static bool RelaunchAsAdmin(string arguments)
        {
            try
            {
                string exe = Process.GetCurrentProcess().MainModule.FileName;
                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = exe,
                    Arguments = arguments ?? "",
                    UseShellExecute = true,
                    Verb = "runas"
                };
                Process.Start(psi);
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static string GetFirmwareTypeString()
        {
            try
            {
                int fwType;
                if (GetFirmwareType(out fwType))
                {
                    if (fwType == 2) return "UEFI";
                    if (fwType == 1) return "BIOS";
                }
            }
            catch { }

            try
            {
                object regFw = Registry.GetValue(@"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control", "PEFirmwareType", null);
                if (regFw is int)
                {
                    int val = (int)regFw;
                    if (val == 2) return "UEFI";
                    if (val == 1) return "BIOS";
                }
            }
            catch { }

            return "Desconocido";
        }

        public static bool? ReadSecureBootEnabled()
        {
            try
            {
                object val = Registry.GetValue(@"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\SecureBoot\State", "UEFISecureBootEnabled", null);
                if (val is int) return ((int)val) == 1;
            }
            catch { }
            return null;
        }

        public static bool ReadFastStartupEnabled()
        {
            try
            {
                object val = Registry.GetValue(@"HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Power", "HiberbootEnabled", 0);
                if (val is int) return ((int)val) == 1;
            }
            catch { }
            return false;
        }

        // Fin de la partición de un volumen, en KB desde el inicio del disco (-1 si no se pudo leer). Solo lee: no pide permisos.
        public static long VolumeEndKb(string letter)
        {
            int disk, part;
            List<long[]> parts;
            long usableStart, usableEnd;
            if (!TryGetDiskNumberForVolume(letter, out disk, out part) || !TryReadGptLayout(disk, out parts, out usableStart, out usableEnd)) return -1;
            foreach (long[] p in parts)
                if (p[2] == part) return (p[0] + p[1]) / 1024;
            return -1;
        }

        // Hueco sin asignar más grande del disco donde está el volumen, en MB (0 si no hay o no se pudo leer).
        public static long LargestFreeExtentMb(string letter)
        {
            int disk, part;
            List<long[]> parts;
            long pos, usableEnd, best = 0;
            if (!TryGetDiskNumberForVolume(letter, out disk, out part) || !TryReadGptLayout(disk, out parts, out pos, out usableEnd)) return 0;
            parts.Sort(delegate(long[] a, long[] b) { return a[0].CompareTo(b[0]); });
            foreach (long[] p in parts)
            {
                best = Math.Max(best, p[0] - pos);
                pos = Math.Max(pos, p[0] + p[1]);
            }
            return Math.Max(best, usableEnd - pos) / (1024L * 1024L);
        }

        // DRIVE_LAYOUT_INFORMATION_EX: cabecera de 48 bytes y una PARTITION_INFORMATION_EX de 144 por partición. Solo GPT.
        private static bool TryReadGptLayout(int disk, out List<long[]> parts, out long usableStart, out long usableEnd)
        {
            parts = new List<long[]>();
            usableStart = usableEnd = 0;
            using (SafeFileHandle h = CreateFileW(string.Format(@"\\.\PhysicalDrive{0}", disk), 0, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero))
            {
                if (h.IsInvalid) return false;
                const int size = 48 + 144 * 128;
                IntPtr ptr = Marshal.AllocHGlobal(size);
                try
                {
                    uint ret;
                    if (!DeviceIoControl(h, IOCTL_DISK_GET_DRIVE_LAYOUT_EX, IntPtr.Zero, 0, ptr, (uint)size, out ret, IntPtr.Zero)) return false;
                    if (Marshal.ReadInt32(ptr, 0) != 1) return false; // PARTITION_STYLE_GPT
                    int count = Marshal.ReadInt32(ptr, 4);
                    usableStart = Marshal.ReadInt64(ptr, 24);
                    usableEnd = usableStart + Marshal.ReadInt64(ptr, 32);
                    for (int i = 0; i < count && 48 + 144 * (i + 1) <= size; i++)
                    {
                        int at = 48 + 144 * i;
                        long length = Marshal.ReadInt64(ptr, at + 16);
                        if (length > 0) parts.Add(new[] { Marshal.ReadInt64(ptr, at + 8), length, (long)Marshal.ReadInt32(ptr, at + 24) });
                    }
                    return true;
                }
                finally
                {
                    Marshal.FreeHGlobal(ptr);
                }
            }
        }

        public static bool TryGetDriveTotalBytes(string letter, out ulong totalBytes)
        {
            totalBytes = 0;
            try
            {
                ulong freeAvail, totalFree;
                if (GetDiskFreeSpaceExW(letter + @":\", out freeAvail, out totalBytes, out totalFree))
                    return true;
            }
            catch { }
            totalBytes = 0;
            return false;
        }

        public static SafeFileHandle OpenPhysicalDiskForWrite(int diskNumber)
        {
            return CreateFileW(
                string.Format(@"\\.\PhysicalDrive{0}", diskNumber),
                GENERIC_READ | GENERIC_WRITE,
                FILE_SHARE_READ | FILE_SHARE_WRITE,
                IntPtr.Zero,
                OPEN_EXISTING,
                FILE_FLAG_WRITE_THROUGH | FILE_FLAG_NO_BUFFERING,
                IntPtr.Zero);
        }

        public static SafeFileHandle LockAndDismountVolume(string letterWithoutColon)
        {
            string volPath = string.Format(@"\\.\{0}:", letterWithoutColon);
            SafeFileHandle h = CreateFileW(volPath, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero);
            if (h == null || h.IsInvalid) return null;
            uint returned;
            bool locked = false;
            for (int i = 0; i < 10 && !locked; i++)
            {
                locked = DeviceIoControl(h, FSCTL_LOCK_VOLUME, IntPtr.Zero, 0, IntPtr.Zero, 0, out returned, IntPtr.Zero);
                if (!locked) Thread.Sleep(300);
            }
            if (!locked)
            {
                h.Dispose();
                throw new InvalidOperationException("No se pudo bloquear la unidad " + letterWithoutColon + ": porque algún programa la está usando. Cierra las ventanas del Explorador o programas abiertos en esa unidad y vuelve a intentarlo.");
            }
            DeviceIoControl(h, FSCTL_DISMOUNT_VOLUME, IntPtr.Zero, 0, IntPtr.Zero, 0, out returned, IntPtr.Zero);
            return h;
        }

        public static List<UsbDriveInfo> EnumerateUsbDrives()
        {
            Dictionary<int, UsbDriveInfo> byDisk = new Dictionary<int, UsbDriveInfo>();
            try
            {
                DriveInfo[] drives = DriveInfo.GetDrives();
                foreach (DriveInfo d in drives)
                {
                    if (d.DriveType != DriveType.Removable && d.DriveType != DriveType.Fixed) continue;
                    string letter = d.Name.Substring(0, 1).ToUpperInvariant();
                    if (letter == "C") continue;

                    int diskNum;
                    if (!TryGetDiskNumberForVolume(letter, out diskNum)) continue;

                    string name;
                    uint busType;
                    bool removable;
                    if (!TryQueryStorageDescriptor(diskNum, out name, out busType, out removable)) continue;

                    // BusTypeUsb == 7
                    if (busType != 7 && !(removable && d.DriveType == DriveType.Removable)) continue;

                    UsbDriveInfo info;
                    if (!byDisk.TryGetValue(diskNum, out info))
                    {
                        ulong sizeBytes = TryGetDiskSize(diskNum);
                        if (sizeBytes == 0 && d.IsReady) sizeBytes = (ulong)d.TotalSize;
                        info = new UsbDriveInfo
                        {
                            DiskNumber = diskNum,
                            FriendlyName = string.IsNullOrEmpty(name) ? "Unidad USB" : name,
                            SizeBytes = sizeBytes,
                            DriveLetters = letter + ":",
                            DevicePath = string.Format(@"\\.\PhysicalDrive{0}", diskNum)
                        };
                        byDisk[diskNum] = info;
                    }
                    else
                    {
                        info.DriveLetters += ", " + letter + ":";
                    }
                }
            }
            catch { }

            for (int n = 1; n <= 12; n++)
            {
                if (byDisk.ContainsKey(n)) continue;
                string name;
                uint busType;
                bool removable;
                if (!TryQueryStorageDescriptor(n, out name, out busType, out removable)) continue;
                if (busType != 7) continue;
                ulong sizeBytes = TryGetDiskSize(n);
                if (sizeBytes < 100UL * 1024 * 1024) continue;
                byDisk[n] = new UsbDriveInfo
                {
                    DiskNumber = n,
                    FriendlyName = string.IsNullOrEmpty(name) ? "Unidad USB" : name,
                    SizeBytes = sizeBytes,
                    DriveLetters = "",
                    DevicePath = string.Format(@"\\.\PhysicalDrive{0}", n)
                };
            }

            List<UsbDriveInfo> result = new List<UsbDriveInfo>(byDisk.Values);
            result.Sort(delegate(UsbDriveInfo a, UsbDriveInfo b) { return a.DiskNumber.CompareTo(b.DiskNumber); });
            return result;
        }

        private static bool TryGetDiskNumberForVolume(string letter, out int diskNumber)
        {
            int partition;
            return TryGetDiskNumberForVolume(letter, out diskNumber, out partition);
        }

        private static bool TryGetDiskNumberForVolume(string letter, out int diskNumber, out int partition)
        {
            diskNumber = -1;
            partition = -1;
            using (SafeFileHandle h = CreateFileW(string.Format(@"\\.\{0}:", letter), 0, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero))
            {
                if (h.IsInvalid) return false;
                int size = Marshal.SizeOf(typeof(STORAGE_DEVICE_NUMBER));
                IntPtr ptr = Marshal.AllocHGlobal(size);
                try
                {
                    uint ret;
                    if (!DeviceIoControl(h, IOCTL_STORAGE_GET_DEVICE_NUMBER, IntPtr.Zero, 0, ptr, (uint)size, out ret, IntPtr.Zero))
                        return false;
                    STORAGE_DEVICE_NUMBER sdn = (STORAGE_DEVICE_NUMBER)Marshal.PtrToStructure(ptr, typeof(STORAGE_DEVICE_NUMBER));
                    diskNumber = (int)sdn.DeviceNumber;
                    partition = (int)sdn.PartitionNumber;
                    return true;
                }
                finally
                {
                    Marshal.FreeHGlobal(ptr);
                }
            }
        }

        private static bool TryQueryStorageDescriptor(int diskNumber, out string friendlyName, out uint busType, out bool removable)
        {
            friendlyName = "";
            busType = 0;
            removable = false;

            using (SafeFileHandle h = CreateFileW(string.Format(@"\\.\PhysicalDrive{0}", diskNumber), 0, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero))
            {
                if (h.IsInvalid) return false;
                STORAGE_PROPERTY_QUERY query = new STORAGE_PROPERTY_QUERY { PropertyId = 0, QueryType = 0 };
                int qSize = Marshal.SizeOf(query);
                int outSize = 1024;
                IntPtr qPtr = Marshal.AllocHGlobal(qSize);
                IntPtr outPtr = Marshal.AllocHGlobal(outSize);
                try
                {
                    Marshal.StructureToPtr(query, qPtr, false);
                    uint ret;
                    if (!DeviceIoControl(h, IOCTL_STORAGE_QUERY_PROPERTY, qPtr, (uint)qSize, outPtr, (uint)outSize, out ret, IntPtr.Zero))
                        return false;
                    STORAGE_DEVICE_DESCRIPTOR_HEADER hdr = (STORAGE_DEVICE_DESCRIPTOR_HEADER)Marshal.PtrToStructure(outPtr, typeof(STORAGE_DEVICE_DESCRIPTOR_HEADER));
                    busType = hdr.BusType;
                    removable = hdr.RemovableMedia != 0;

                    string vendor = ReadAnsiAtOffset(outPtr, outSize, hdr.VendorIdOffset);
                    string product = ReadAnsiAtOffset(outPtr, outSize, hdr.ProductIdOffset);
                    friendlyName = (vendor + " " + product).Trim();
                    return true;
                }
                finally
                {
                    Marshal.FreeHGlobal(qPtr);
                    Marshal.FreeHGlobal(outPtr);
                }
            }
        }

        private static string ReadAnsiAtOffset(IntPtr basePtr, int maxLen, uint offset)
        {
            if (offset == 0 || offset >= (uint)maxLen) return "";
            StringBuilder sb = new StringBuilder();
            for (int i = (int)offset; i < maxLen; i++)
            {
                byte b = Marshal.ReadByte(basePtr, i);
                if (b == 0) break;
                sb.Append((char)b);
            }
            return sb.ToString().Trim();
        }

        private static ulong TryGetDiskSize(int diskNumber)
        {
            using (SafeFileHandle h = CreateFileW(string.Format(@"\\.\PhysicalDrive{0}", diskNumber), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero))
            {
                if (h.IsInvalid) return 0;
                IntPtr outPtr = Marshal.AllocHGlobal(8);
                try
                {
                    uint ret;
                    if (DeviceIoControl(h, IOCTL_DISK_GET_LENGTH_INFO, IntPtr.Zero, 0, outPtr, 8, out ret, IntPtr.Zero))
                        return (ulong)Marshal.ReadInt64(outPtr);
                }
                finally
                {
                    Marshal.FreeHGlobal(outPtr);
                }
            }
            return 0;
        }

        public static Task<PcDiagnostics> RunDiagnosticCheckAsync()
        {
            return Task.Factory.StartNew(delegate()
            {
                Stopwatch sw = Stopwatch.StartNew();
                PcDiagnostics diag = new PcDiagnostics();
                diag.Is64Bit = Environment.Is64BitOperatingSystem;

                MEMORYSTATUSEX mem = new MEMORYSTATUSEX { dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX)) };
                if (GlobalMemoryStatusEx(ref mem))
                    diag.RamGb = mem.ullTotalPhys / (1024.0 * 1024.0 * 1024.0);

                ulong freeAvail, totalBytes, totalFree;
                if (GetDiskFreeSpaceExW(@"C:\", out freeAvail, out totalBytes, out totalFree))
                {
                    diag.CDriveFreeGb = freeAvail / (1024.0 * 1024.0 * 1024.0);
                    diag.CDriveTotalGb = totalBytes / (1024.0 * 1024.0 * 1024.0);
                }

                diag.FirmwareType = GetFirmwareTypeString();
                diag.SecureBootEnabled = diag.FirmwareType == "UEFI" ? ReadSecureBootEnabled() : null;
                diag.FastStartupEnabled = ReadFastStartupEnabled();
                diag.BitLockerState = ProbeBitLockerFast();

                string tempLabel;
                string tempLetter = IsoOps.FindExistingTempPartition(out tempLabel);
                if (!string.IsNullOrEmpty(tempLetter))
                {
                    diag.HasTempPartition = true;
                    diag.TempDriveLetter = tempLetter;
                    diag.TempPartitionLabel = tempLabel;
                }

                diag.UsbDrives = EnumerateUsbDrives();

                if (diag.RamGb < 3.5)
                    diag.Warnings.Add("Se recomiendan al menos 4 GB de RAM.");
                if (diag.FirmwareType != "UEFI")
                    diag.Warnings.Add("Tu PC usa BIOS heredada (no UEFI): usa el modo de pendrive USB.");
                if (diag.SecureBootEnabled == true)
                    diag.Warnings.Add("Secure Boot activo: bloquea el modo sin USB. Desactívalo en BIOS/UEFI antes de arrancar (luego puedes reactivarlo en AnuraOS con sbctl).");
                if (diag.BitLockerState == "Activo")
                    diag.Warnings.Add("BitLocker está activo en C:: suspéndelo en Windows antes de achicar la partición.");

                sw.Stop();
                diag.CheckDurationMs = sw.ElapsedMilliseconds;
                return diag;
            });
        }

        private static string ProbeBitLockerFast()
        {
            // Consulta directa vía Shell COM (no requiere admin y responde en ~50-100 ms incluso en LTSC/HDD)
            try
            {
                Type shellType = Type.GetTypeFromProgID("Shell.Application");
                if (shellType != null)
                {
                    object shell = Activator.CreateInstance(shellType);
                    object ns = shellType.InvokeMember("NameSpace", System.Reflection.BindingFlags.InvokeMethod, null, shell, new object[] { 17 });
                    if (ns != null)
                    {
                        object item = ns.GetType().InvokeMember("ParseName", System.Reflection.BindingFlags.InvokeMethod, null, ns, new object[] { @"C:\" });
                        if (item != null)
                        {
                            object prop = item.GetType().InvokeMember("ExtendedProperty", System.Reflection.BindingFlags.InvokeMethod, null, item, new object[] { "System.Volume.BitLockerProtection" });
                            if (prop != null)
                            {
                                int code = Convert.ToInt32(prop);
                                if (code == 0 || code == 2 || code == 5) return "Apagado";
                                if (code == 1 || code == 3 || code == 6) return "Activo";
                                if (code == 4) return "Descifrando";
                            }
                        }
                    }
                }
            }
            catch { }

            if (!IsAdministrator())
                return "No disponible";

            try
            {
                string manageBde = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), "manage-bde.exe");
                if (!File.Exists(manageBde))
                    return "No disponible";

                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = manageBde,
                    Arguments = "-status C:",
                    UseShellExecute = false,
                    RedirectStandardInput = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true,
                    CreateNoWindow = true,
                    StandardOutputEncoding = Encoding.UTF8
                };

                using (Process p = Process.Start(psi))
                {
                    if (p == null) return "No disponible";
                    try { p.StandardInput.Close(); } catch { }
                    Task<string> outTask = p.StandardOutput.ReadToEndAsync();
                    if (!p.WaitForExit(2500))
                    {
                        try { p.Kill(); } catch { }
                        return "No disponible";
                    }
                    string text = outTask.Wait(500) ? outTask.Result : "";
                    string lower = text.ToLowerInvariant();
                    if (lower.Contains("protection on") || lower.Contains("protección activada") || lower.Contains("percentage encrypted: 100") || lower.Contains("porcentaje cifrado: 100"))
                        return "Activo";
                    if (lower.Contains("protection off") || lower.Contains("protección desactivada") || lower.Contains("fully decrypted") || lower.Contains("totalmente descifrado"))
                        return "Apagado";
                    if (p.ExitCode != 0)
                        return "No disponible";
                    return "Apagado";
                }
            }
            catch
            {
                return "No disponible";
            }
        }
    }
}
