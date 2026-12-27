using System;
using System.IO;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Windows;
using System.Windows.Media.Imaging;

[assembly: AssemblyTitle("Instalar AnuraOS")]
[assembly: AssemblyDescription("Asistente de instalación de AnuraOS para Windows")]
[assembly: AssemblyProduct("AnuraOS")]
[assembly: AssemblyVersion("2.0.0.0")]
[assembly: AssemblyFileVersion("2.0.0.0")]

namespace AnuraInstaller
{
    public static class App
    {
        public static BitmapImage LoadEmbeddedLogo()
        {
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream s = asm.GetManifestResourceStream("anura-logo.png"))
                {
                    if (s == null) return null;
                    BitmapImage bmp = new BitmapImage();
                    bmp.BeginInit();
                    bmp.CacheOption = BitmapCacheOption.OnLoad;
                    bmp.StreamSource = s;
                    bmp.EndInit();
                    bmp.Freeze();
                    return bmp;
                }
            }
            catch
            {
                return null;
            }
        }

        [STAThread]
        public static int Main(string[] args)
        {
            if (args != null && args.Length > 0)
            {
                if (args[0] == "--diag")
                    return RunDiagCli(args.Length > 1 ? args[1] : null);
                if (args[0] == "--check-iso" && args.Length > 1)
                    return RunIsoCheckCli(args[1], args.Length > 2 ? args[2] : null);
            }

            string preIso = null;
            string preMode = null;
            int preReserve = -1;
            bool resume = false;
            if (args != null)
            {
                foreach (string a in args)
                {
                    if (a.StartsWith("--iso=")) preIso = a.Substring(6).Trim('"');
                    else if (a.StartsWith("--mode=")) preMode = a.Substring(7);
                    else if (a.StartsWith("--espacio="))
                    {
                        int gb;
                        if (int.TryParse(a.Substring(10), out gb) && gb >= 0) preReserve = gb;
                    }
                    else if (a == "--continuar") resume = true;
                }
            }
            // La tarea que nos abrió tras el reinicio es de un solo uso.
            if (resume) IsoOps.RemoveResumeTask();

            Application app = new Application();
            MainWindow win = new MainWindow(preIso, preMode, preReserve);
            win.ResumeAfterReboot = resume && preMode == "nousb";
            return app.Run(win);
        }

        private static void WriteCliOutput(string outPath, string text)
        {
            if (!string.IsNullOrEmpty(outPath))
            {
                File.WriteAllText(outPath, text, new UTF8Encoding(false));
                return;
            }
            NativeWin32.AttachConsole(-1);
            Console.OutputEncoding = Encoding.UTF8;
            Console.WriteLine(text);
        }

        private static int RunDiagCli(string outPath)
        {
            PcDiagnostics d = NativeWin32.RunDiagnosticCheckAsync().GetAwaiter().GetResult();
            StringBuilder sb = new StringBuilder();
            sb.AppendLine(string.Format("DuracionMs={0}", d.CheckDurationMs));
            sb.AppendLine(string.Format("Arch64={0}", d.Is64Bit));
            sb.AppendLine(string.Format("RamGB={0:0.0}", d.RamGb));
            sb.AppendLine(string.Format("CDiskFreeGB={0:0.0}", d.CDriveFreeGb));
            sb.AppendLine(string.Format("CDiskTotalGB={0:0.0}", d.CDriveTotalGb));
            sb.AppendLine(string.Format("HuecoSinAsignarMB={0}", NativeWin32.LargestFreeExtentMb("C")));
            sb.AppendLine(string.Format("EspacioMaxAnuraGB={0}", IsoOps.MaxReserveGb(d.CDriveFreeGb)));
            sb.AppendLine(string.Format("Firmware={0}", d.FirmwareType));
            sb.AppendLine(string.Format("SecureBoot={0}", d.SecureBootEnabled.HasValue ? (d.SecureBootEnabled.Value ? "Activo" : "Apagado") : "No disponible"));
            sb.AppendLine(string.Format("BitLocker={0}", d.BitLockerState));
            sb.AppendLine(string.Format("InicioRapido={0}", d.FastStartupEnabled ? "Activo" : "Apagado"));
            sb.AppendLine(string.Format("TempPartition={0}", d.HasTempPartition ? d.TempDriveLetter + ": (" + d.TempPartitionLabel + ")" : "No"));
            sb.AppendLine(string.Format("UsbCount={0}", d.UsbDrives.Count));
            foreach (UsbDriveInfo u in d.UsbDrives)
                sb.AppendLine("USB=" + u.DisplayText);
            foreach (string w in d.Warnings)
                sb.AppendLine("WARN=" + w);
            WriteCliOutput(outPath, sb.ToString());
            return 0;
        }

        private static int RunIsoCheckCli(string isoPath, string outPath)
        {
            StringBuilder log = new StringBuilder();
            string err = IsoOps.ValidateIsoAsync(isoPath, delegate(string l) { log.AppendLine(l); }, CancellationToken.None).GetAwaiter().GetResult();
            if (!string.IsNullOrEmpty(err)) log.AppendLine("ERROR=" + err);
            else log.AppendLine("ISO_OK=True");
            WriteCliOutput(outPath, log.ToString());
            return string.IsNullOrEmpty(err) ? 0 : 1;
        }
    }
}
