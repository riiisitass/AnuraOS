using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Threading;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace AnuraInstaller
{
    // Uso: Pruebas.exe calculos | capturas <carpeta> | disco <carpeta> (administrador; todo ocurre en un .vhdx que se crea y se borra)
    public static class Pruebas
    {
        private static int _fallos;

        private static void Ok(bool bien, string que)
        {
            Console.WriteLine((bien ? "  bien   " : "  FALLA  ") + que);
            if (!bien) _fallos++;
        }

        [STAThread]
        public static int Main(string[] args)
        {
            Console.OutputEncoding = Encoding.UTF8;
            string que = args.Length > 0 ? args[0] : "calculos";
            try
            {
                if (que == "calculos") Calculos();
                else if (que == "capturas") Capturas(args[1]);
                else if (que == "disco") Disco(args[1]);
            }
            catch (Exception ex) { Ok(false, ex.ToString()); }
            Console.WriteLine(_fallos == 0 ? "Todo bien" : _fallos + " fallos");
            return _fallos;
        }

        private static void Calculos()
        {
            Ok(IsoOps.MaxReserveGb(12) == 0 && IsoOps.MaxReserveGb(85) == 0, "sin sitio para 60 GB no se ofrece nada");
            Ok(IsoOps.MaxReserveGb(86) == 60, "con 86 GB libres se ofrecen 60");
            Ok(IsoOps.MaxReserveGb(300) == 270, "con 300 GB libres se ofrecen 270 (quedan más de 20 para Windows)");
            Ok(IsoOps.NeededShrinkMb(0) == 5120 && IsoOps.NeededShrinkMb(61440) == 66940, "MB que se le piden a Windows");
            ShrinkSpaceException sx = new ShrinkSpaceException(30000, 200000, 66940);
            Ok(!sx.LacksFreeSpace && sx.Message.Contains("66940"), "si hay sitio pero Windows no lo suelta, se ofrece arreglarlo");
            Ok(new ShrinkSpaceException(30000, 40000, 66940).LacksFreeSpace, "si de verdad falta sitio, se dice");
            long fin = NativeWin32.VolumeEndKb("C");
            Ok(fin > 0, "se lee dónde termina C: (KB " + fin + ")");
            Console.WriteLine("  hueco sin asignar más grande: " + NativeWin32.LargestFreeExtentMb("C") + " MB");
        }

        private static void Capturas(string carpeta)
        {
            Directory.CreateDirectory(carpeta);
            Application app = new Application();
            foreach (double libre in new[] { 300.0, 50.0 })
            {
                MainWindow w = new MainWindow(null, "nousb", -1);
                w.ShowActivated = false; w.WindowStartupLocation = WindowStartupLocation.Manual; w.Left = -4000; w.Top = 0; w.ShowInTaskbar = false;
                w.Show();
                Esperar(1500);
                PcDiagnostics d = new PcDiagnostics { Is64Bit = true, RamGb = 16, CDriveFreeGb = libre, CDriveTotalGb = 476, FirmwareType = "UEFI", SecureBootEnabled = false, BitLockerState = "Apagado" };
                w.ApplyDiagnostics(d);
                w.SwitchStep(1);
                Esperar(1200);
                FrameworkElement raiz = (FrameworkElement)w.Content;
                RenderTargetBitmap bmp = new RenderTargetBitmap((int)raiz.ActualWidth, (int)raiz.ActualHeight, 96, 96, PixelFormats.Pbgra32);
                DrawingVisual dv = new DrawingVisual();
                using (DrawingContext dc = dv.RenderOpen())
                {
                    Rect r = new Rect(0, 0, raiz.ActualWidth, raiz.ActualHeight);
                    dc.DrawRectangle(w.Background, null, r);
                    dc.DrawRectangle(new VisualBrush(raiz), null, r);
                }
                bmp.Render(dv);
                PngBitmapEncoder png = new PngBitmapEncoder();
                png.Frames.Add(BitmapFrame.Create(bmp));
                string f = Path.Combine(carpeta, "libre-" + libre + ".png");
                using (FileStream fs = File.Create(f)) png.Save(fs);
                Ok(new FileInfo(f).Length > 10000, f);
                w.Hide();
            }
        }

        private static void Esperar(int ms)
        {
            DispatcherFrame marco = new DispatcherFrame();
            DispatcherTimer t = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(ms) };
            t.Tick += delegate { t.Stop(); marco.Continue = false; };
            t.Start();
            Dispatcher.PushFrame(marco);
        }

        private static ProcResult Dp(params string[] lineas)
        {
            string f = Path.Combine(Path.GetTempPath(), "anura-prueba.txt");
            File.WriteAllText(f, string.Join("\r\n", lineas) + "\r\nexit", Encoding.ASCII);
            try { return IsoOps.RunProcessWithTimeoutAsync(IsoOps.SystemExe("diskpart.exe"), "/s \"" + f + "\"", 120000, null, CancellationToken.None).GetAwaiter().GetResult(); }
            finally { File.Delete(f); }
        }

        private static string Libre(string salvo)
        {
            for (char c = 'Z'; c > 'M'; c--)
                if (c.ToString() != salvo && !Directory.Exists(c + ":\\") && Array.IndexOf(Environment.GetLogicalDrives(), c + ":\\") < 0) return c.ToString();
            throw new Exception("no hay letra libre");
        }

        private static ulong Total(string v) { ulong t; NativeWin32.TryGetDriveTotalBytes(v, out t); return t / 1048576; }

        private static void Disco(string carpeta)
        {
            if (!NativeWin32.IsAdministrator()) { Ok(false, "hace falta administrador"); return; }
            Directory.CreateDirectory(carpeta);
            // hueco antes, partición de recuperación después: como los discos reales con más historia
            foreach (bool conVecinos in new[] { false, true })
            foreach (string caso in new[] { "arrepentido", "instalado", "sin-reserva", "falla" })
            {
                string vhd = Path.Combine(carpeta, "prueba.vhdx");
                if (File.Exists(vhd)) { Ok(false, "ya existe " + vhd + ": no se toca"); return; }
                string v = Libre(null), t = Libre(v), h = "M";
                if (Array.IndexOf(Environment.GetLogicalDrives(), "M:\\") >= 0) { Ok(false, "la letra M está ocupada"); return; }
                Console.WriteLine((conVecinos ? "[con vecinos] " : "[solo] ") + caso + "  " + v + ": y " + t + ":");
                try
                {
                    List<string> l = new List<string> { "create vdisk file=\"" + vhd + "\" maximum=130000 type=expandable", "attach vdisk", "convert gpt" };
                    if (conVecinos) l.AddRange(new[] { "create partition primary size=7000", "format fs=ntfs quick label=HUECO", "assign letter=" + h, "create partition primary size=110000", "format fs=ntfs quick label=PRUEBA", "assign letter=" + v, "create partition primary size=600" });
                    else l.AddRange(new[] { "create partition primary", "format fs=ntfs quick label=PRUEBA", "assign letter=" + v });
                    ProcResult p = Dp(l.ToArray());
                    if (p.ExitCode != 0 || new DriveInfo(v).VolumeLabel != "PRUEBA") { Ok(false, "no se pudo preparar el disco virtual: " + p.StdOut); return; }
                    if (conVecinos)
                    {
                        if (new DriveInfo(h).VolumeLabel != "HUECO") { Ok(false, "no se pudo preparar el hueco"); return; }
                        Dp("select volume " + h, "delete partition override");
                    }
                    if (!Directory.Exists(v + ":\\")) { Ok(false, "el disco virtual perdió el volumen de prueba"); return; }

                    byte[] datos = new byte[20000000]; new Random(7).NextBytes(datos);
                    File.WriteAllBytes(v + ":\\datos.bin", datos);
                    ulong antes = Total(v);
                    long reserva = caso == "sin-reserva" ? 0 : 61440;
                    long huecoAntes = NativeWin32.LargestFreeExtentMb(v);
                    if (caso == "falla")
                    {
                        bool avisa = false;
                        try { IsoOps.CreateTempPartitionAsync(v, "C", reserva, null).GetAwaiter().GetResult(); }
                        catch (InvalidOperationException ex) { avisa = true; Console.WriteLine("  " + ex.Message); }
                        Ok(avisa && Directory.Exists(@"C:\Windows"), "si la letra ya es de otra unidad, falla sin tocarla");
                        Ok(Igual(datos, v), "los archivos siguen iguales");
                        continue;
                    }
                    IsoOps.CreateTempPartitionAsync(v, t, reserva, delegate(string s) { Console.WriteLine("  | " + s); }).GetAwaiter().GetResult();
                    Ok(new DriveInfo(t).VolumeLabel == IsoOps.TempLabel && Total(t) > 5200, "ANURABOOT creada (" + Total(t) + " MB)");
                    Ok(Igual(datos, v), "los archivos siguen iguales tras achicar");
                    if (reserva > 0) Ok(NativeWin32.LargestFreeExtentMb(v) >= reserva - 16, "quedan sin asignar " + NativeWin32.LargestFreeExtentMb(v) + " MB");
                    if (caso == "instalado")
                    {
                        ProcResult q = Dp("select vdisk file=\"" + vhd + "\"", "create partition primary size=61000");
                        Ok(q.ExitCode == 0, "se simula AnuraOS instalado en el hueco");
                    }
                    IsoOps.DeleteTempPartitionAsync(v, t, delegate(string s) { Console.WriteLine("  | " + s); }, CancellationToken.None).GetAwaiter().GetResult();
                    long crecio = (long)Total(v) - (long)antes;
                    if (caso == "instalado")
                    {
                        Ok(crecio < -60000 && crecio > -63000, "C: recupera solo lo temporal (" + crecio + " MB respecto al inicio)");
                        Ok(Dp("select vdisk file=\"" + vhd + "\"", "list partition").StdOut.Contains("59 G"), "la partición de AnuraOS sigue ahí");
                    }
                    else Ok(Math.Abs(crecio) <= 16, "C: vuelve a su tamaño (" + crecio + " MB de diferencia)");
                    Ok(Igual(datos, v), "los archivos siguen iguales tras limpiar");
                    bool frena = false;
                    try { IsoOps.DeleteTempPartitionAsync("C", v, null, CancellationToken.None).GetAwaiter().GetResult(); } catch (InvalidOperationException) { frena = true; }
                    Ok(frena && Directory.Exists(v + ":\\"), "se niega a borrar una unidad que no es ANURABOOT");
                }
                finally
                {
                    Dp("select vdisk file=\"" + vhd + "\"", "detach vdisk");
                    try { File.Delete(vhd); } catch (Exception ex) { Ok(false, "no se pudo borrar el disco virtual: " + ex.Message); }
                }
            }
        }

        private static bool Igual(byte[] datos, string v)
        {
            byte[] b = File.ReadAllBytes(v + ":\\datos.bin");
            if (b.Length != datos.Length) return false;
            for (int i = 0; i < b.Length; i++) if (b[i] != datos[i]) return false;
            return true;
        }
    }
}
