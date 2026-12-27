using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using System.Windows.Threading;
using Microsoft.Win32;

namespace AnuraInstaller
{
    public sealed class MainWindow : Window
    {
        private readonly string _preIso;
        private readonly string _preMode;
        private PcDiagnostics _diag;
        private string _selectedIsoPath = "";
        private string _selectedMode = "nousb"; // nousb | usb
        private CancellationTokenSource _cts;
        private bool _busy;
        private int _currentStep = -1;
        private double _lastPct;
        private bool _isNoUsbHovered;
        private bool _isUsbHovered;

        private Grid _rootGrid;
        private Border _dropOverlay;
        private Border _logoBox;
        private Ellipse _logoGlow;
        private Ellipse _diagDot;
        private TextBlock _diagBadge;
        private Border _adminPill;

        private Border[] _stepCircles = new Border[3];
        private TextBlock[] _stepLabels = new TextBlock[3];
        private Border[] _stepConnectors = new Border[2];
        private Border[] _stepHitAreas = new Border[3];

        private Grid _view1;
        private Grid _view2;
        private Grid _view3;

        private Border _readinessBanner;
        private TextBlock _readinessTitle;
        private TextBlock _readinessSub;
        private ContentControl _readinessIconHost;
        private UniformGrid _diagCardsGrid;
        private Border _cleanupBanner;
        private TextBlock _cleanupTitle;
        private TextBlock _cleanupDesc;
        private Button _btnClean;

        private Border _cardNoUsb;
        private Border _cardUsb;
        private Border _radioNoUsb;
        private Border _radioUsb;
        private Ellipse _radioNoUsbDot;
        private Ellipse _radioUsbDot;
        private Border _recPill;
        private TextBlock _recPillText;
        private StackPanel _usbPickerPanel;
        private ComboBox _usbCombo;
        private TextBlock _isoPathTxt;
        private TextBlock _isoMetaTxt;
        private CheckBox _chkFastBoot;
        private Border _spacePanel;
        private CheckBox _chkSpace;
        private Slider _spaceSlider;
        private TextBlock _spaceValueTxt;
        private TextBlock _spaceHintTxt;
        private readonly int _preReserve;    // GB elegidos antes de reiniciar o de pedir permisos (-1: nada elegido)
        private bool _spaceTouched;          // la persona ya eligió: volver a analizar el PC no se lo cambia
        private bool _spaceUpdating;
        private long _freeExtentMb;
        private int _spaceCapGb = int.MaxValue;    // lo que Windows dijo que deja quitar, si ya se le preguntó
        private Border _step2WarnBox;
        private ContentControl _step2WarnIconHost;
        private TextBlock _step2WarnTxt;
        private Button _btnStart;

        private Border _progCard;
        private Ellipse _progDot;
        private TextBlock _progTitle;
        private TextBlock _progSub;
        private TextBlock _progPctTxt;
        private Border _progTrack;
        private Border _progFill;
        private Border _progShimmer;
        private TextBox _logBox;
        private Button _btnCopyLog;
        private Button _btnCancel;
        private Button _btnRebootNow;
        private Button _btnDoneBack;

        public MainWindow(string preIso, string preMode, int preReserve)
        {
            _preReserve = preReserve;
            _preIso = preIso;
            _preMode = preMode;

            Title = "Instalar AnuraOS";
            Width = 940;
            Height = 696;
            MinWidth = 840;
            MinHeight = 636;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = UiTheme.WindowBgBrush();
            Foreground = UiTheme.Br(UiTheme.ColFg);
            FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI");
            AllowDrop = true;

            UiTheme.ApplyDarkScrollBarResources(this);

            SourceInitialized += delegate
            {
                IntPtr hwnd = new WindowInteropHelper(this).Handle;
                NativeWin32.ApplyDarkTitleBar(hwnd);
            };
            Loaded += delegate { OnWindowLoaded(); };

            PreviewDragOver += OnWindowDragOver;
            PreviewDragLeave += OnWindowDragLeave;
            Drop += OnWindowDrop;

            Content = BuildRootUi();
        }

        private string CurrentTempLabel()
        {
            return (_diag != null && !string.IsNullOrEmpty(_diag.TempPartitionLabel)) ? _diag.TempPartitionLabel : IsoOps.TempLabel;
        }

        private UIElement BuildRootUi()
        {
            Grid host = new Grid();

            _rootGrid = new Grid { Margin = new Thickness(30, 22, 30, 24) };
            _rootGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            _rootGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            _rootGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

            // 1) Encabezado
            DockPanel header = new DockPanel { Margin = new Thickness(0, 0, 0, 18) };

            StackPanel brand = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Grid emblemWrap = new Grid { Width = 54, Height = 54, Margin = new Thickness(0, 0, 14, 0) };
            _logoGlow = new Ellipse
            {
                Width = 54,
                Height = 54,
                Fill = UiTheme.AuraGlowBrush(),
                Opacity = 0.42
            };
            _logoBox = new Border
            {
                Width = 44,
                Height = 44,
                Background = Brushes.Transparent,
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center
            };
            var bmp = App.LoadEmbeddedLogo();
            if (bmp != null)
            {
                Icon = bmp;
                Image logoImg = new Image { Source = bmp, Width = 44, Height = 44, Stretch = Stretch.Uniform };
                RenderOptions.SetBitmapScalingMode(logoImg, BitmapScalingMode.HighQuality);
                _logoBox.Child = logoImg;
            }
            emblemWrap.Children.Add(_logoGlow);
            emblemWrap.Children.Add(_logoBox);
            brand.Children.Add(emblemWrap);

            StackPanel titles = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            titles.Children.Add(new TextBlock
            {
                Text = "Instalar AnuraOS",
                FontSize = 22,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong)
            });
            titles.Children.Add(new TextBlock
            {
                Text = "Asistente para Windows · arranque UEFI sin USB o pendrive en un clic",
                FontSize = 12.5,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                Margin = new Thickness(0, 2, 0, 0)
            });
            brand.Children.Add(titles);
            DockPanel.SetDock(brand, Dock.Left);
            header.Children.Add(brand);

            StackPanel headerPills = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = HorizontalAlignment.Right
            };

            bool isAdmin = NativeWin32.IsAdministrator();
            Color adminFg = isAdmin ? UiTheme.ColSuccess : UiTheme.ColWarn;
            Color adminBg = isAdmin ? UiTheme.ColSuccessBg : UiTheme.ColWarnBg;
            _adminPill = new Border
            {
                CornerRadius = new CornerRadius(15),
                Background = UiTheme.Br(adminBg),
                Padding = new Thickness(12, 6, 13, 6),
                Margin = new Thickness(0, 0, 8, 0),
                VerticalAlignment = VerticalAlignment.Center
            };
            StackPanel adminRow = new StackPanel { Orientation = Orientation.Horizontal };
            UIElement shieldIco = UiTheme.MakeIcon(UiTheme.IconShield, adminFg, 13);
            FrameworkElement shieldFe = shieldIco as FrameworkElement;
            if (shieldFe != null) shieldFe.Margin = new Thickness(0, 0, 6, 0);
            adminRow.Children.Add(shieldIco);
            adminRow.Children.Add(new TextBlock
            {
                Text = isAdmin ? "Administrador" : "Sin elevar",
                FontSize = 11.5,
                FontWeight = FontWeights.SemiBold,
                Foreground = UiTheme.Br(adminFg)
            });
            _adminPill.Child = adminRow;
            headerPills.Children.Add(_adminPill);

            Border diagPill = new Border
            {
                CornerRadius = new CornerRadius(15),
                Background = UiTheme.Br(UiTheme.ColSurface),
                Padding = new Thickness(12, 6, 13, 6),
                VerticalAlignment = VerticalAlignment.Center
            };
            StackPanel diagRow = new StackPanel { Orientation = Orientation.Horizontal };
            _diagDot = new Ellipse
            {
                Width = 8,
                Height = 8,
                Fill = UiTheme.Br(UiTheme.ColAccent),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 8, 0)
            };
            _diagBadge = new TextBlock
            {
                Text = "Analizando tu PC…",
                FontSize = 11.5,
                FontWeight = FontWeights.SemiBold,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted)
            };
            diagRow.Children.Add(_diagDot);
            diagRow.Children.Add(_diagBadge);
            diagPill.Child = diagRow;
            headerPills.Children.Add(diagPill);

            DockPanel.SetDock(headerPills, Dock.Right);
            header.Children.Add(headerPills);
            Grid.SetRow(header, 0);
            _rootGrid.Children.Add(header);

            // 2) Stepper en cápsula tonal (cero bordes)
            Border stepperWrap = new Border
            {
                CornerRadius = new CornerRadius(22),
                Background = UiTheme.Br(UiTheme.ColSurface),
                Padding = new Thickness(18, 10, 18, 10),
                Margin = new Thickness(0, 0, 0, 18)
            };
            Grid stepperGrid = new Grid();
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            stepperGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            string[] labels = { "Tu PC", "Método e ISO", "Preparar" };
            for (int i = 0; i < 3; i++)
            {
                int idx = i;
                Border hit = new Border
                {
                    Background = Brushes.Transparent,
                    Cursor = i < 2 ? Cursors.Hand : Cursors.Arrow,
                    Padding = new Thickness(6, 3, 6, 3)
                };
                hit.MouseLeftButtonUp += delegate
                {
                    if (!_busy && idx < 2)
                        SwitchStep(idx);
                };

                StackPanel sp = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
                Border circle = new Border
                {
                    Width = 28,
                    Height = 28,
                    CornerRadius = new CornerRadius(14),
                    Background = UiTheme.MutableBr(UiTheme.ColSurfaceHigh),
                    Margin = new Thickness(0, 0, 10, 0),
                    Child = new TextBlock
                    {
                        Text = (i + 1).ToString(),
                        FontSize = 12,
                        FontWeight = FontWeights.Bold,
                        Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                        HorizontalAlignment = HorizontalAlignment.Center,
                        VerticalAlignment = VerticalAlignment.Center
                    }
                };
                TextBlock lbl = new TextBlock
                {
                    Text = labels[i],
                    FontSize = 13,
                    FontWeight = FontWeights.SemiBold,
                    Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                    VerticalAlignment = VerticalAlignment.Center
                };
                sp.Children.Add(circle);
                sp.Children.Add(lbl);
                hit.Child = sp;

                _stepCircles[i] = circle;
                _stepLabels[i] = lbl;
                _stepHitAreas[i] = hit;
                Grid.SetColumn(hit, i * 2);
                stepperGrid.Children.Add(hit);

                if (i < 2)
                {
                    Border line = new Border
                    {
                        Height = 3,
                        CornerRadius = new CornerRadius(1.5),
                        Background = UiTheme.MutableBr(UiTheme.ColSurfaceHigh),
                        VerticalAlignment = VerticalAlignment.Center,
                        Margin = new Thickness(14, 0, 14, 0)
                    };
                    _stepConnectors[i] = line;
                    Grid.SetColumn(line, i * 2 + 1);
                    stepperGrid.Children.Add(line);
                }
            }
            stepperWrap.Child = stepperGrid;
            Grid.SetRow(stepperWrap, 1);
            _rootGrid.Children.Add(stepperWrap);

            // 3) Vistas
            _view1 = BuildView1();
            _view2 = BuildView2();
            _view3 = BuildView3();
            Grid.SetRow(_view1, 2);
            Grid.SetRow(_view2, 2);
            Grid.SetRow(_view3, 2);
            _rootGrid.Children.Add(_view1);
            _rootGrid.Children.Add(_view2);
            _rootGrid.Children.Add(_view3);

            // 4) Overlay de arrastrar y soltar .iso
            _dropOverlay = new Border
            {
                Visibility = Visibility.Collapsed,
                Background = UiTheme.Br(UiTheme.Tint(UiTheme.ColBgDeep, 224)),
                Padding = new Thickness(32)
            };
            Border dropBox = new Border
            {
                CornerRadius = new CornerRadius(24),
                Background = UiTheme.Br(UiTheme.ColTonal),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                Padding = new Thickness(42, 34, 42, 34)
            };
            StackPanel dropSp = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center };
            Border dropIcon = UiTheme.MakeIconBadge(UiTheme.IconIso, UiTheme.ColOnTonal, 60, 30);
            dropIcon.HorizontalAlignment = HorizontalAlignment.Center;
            dropIcon.Margin = new Thickness(0, 0, 0, 16);
            dropSp.Children.Add(dropIcon);
            dropSp.Children.Add(new TextBlock
            {
                Text = "Suelta aquí tu imagen .iso de AnuraOS",
                FontSize = 18,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColOnTonal),
                HorizontalAlignment = HorizontalAlignment.Center
            });
            dropSp.Children.Add(new TextBlock
            {
                Text = "Se seleccionará automáticamente en «Método e ISO»",
                FontSize = 13,
                Foreground = UiTheme.Br(UiTheme.Tint(UiTheme.ColOnTonal, 200)),
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 6, 0, 0)
            });
            dropBox.Child = dropSp;
            _dropOverlay.Child = dropBox;

            host.Children.Add(_rootGrid);
            host.Children.Add(_dropOverlay);

            SwitchStep(0);
            return host;
        }

        private Grid BuildView1()
        {
            Grid g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            _readinessBanner = new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                Padding = new Thickness(16, 14, 16, 14),
                Margin = new Thickness(4, 0, 4, 12)
            };
            DockPanel rbDock = new DockPanel();
            _readinessIconHost = new ContentControl
            {
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 14, 0),
                Content = UiTheme.MakeIconBadge(UiTheme.IconChip, UiTheme.ColAccent, 40, 20)
            };
            DockPanel.SetDock(_readinessIconHost, Dock.Left);
            rbDock.Children.Add(_readinessIconHost);

            StackPanel rbTxt = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            _readinessTitle = new TextBlock
            {
                Text = "Revisando hardware y arranque del equipo…",
                FontSize = 14,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong)
            };
            _readinessSub = new TextBlock
            {
                Text = "Diagnóstico rápido en paralelo sin bloquear discos HDD ni ediciones LTSC.",
                FontSize = 12,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                Margin = new Thickness(0, 3, 0, 0)
            };
            rbTxt.Children.Add(_readinessTitle);
            rbTxt.Children.Add(_readinessSub);
            rbDock.Children.Add(rbTxt);
            _readinessBanner.Child = rbDock;
            Grid.SetRow(_readinessBanner, 0);
            g.Children.Add(_readinessBanner);

            _diagCardsGrid = new UniformGrid { Columns = 2, Rows = 3, VerticalAlignment = VerticalAlignment.Top };
            Grid.SetRow(_diagCardsGrid, 1);
            g.Children.Add(_diagCardsGrid);

            _cleanupBanner = new Border
            {
                Visibility = Visibility.Collapsed,
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.Br(UiTheme.ColWarnBg),
                Padding = new Thickness(16, 12, 16, 12),
                Margin = new Thickness(4, 8, 4, 4)
            };
            DockPanel cp = new DockPanel();
            UIElement warnBadge = UiTheme.MakeIconBadge(UiTheme.IconAlert, UiTheme.ColWarn, 36, 18);
            FrameworkElement warnFe = warnBadge as FrameworkElement;
            if (warnFe != null) warnFe.Margin = new Thickness(0, 0, 12, 0);
            DockPanel.SetDock(warnBadge, Dock.Left);
            cp.Children.Add(warnBadge);

            _btnClean = UiTheme.MakeButton("Limpiar ANURABOOT", "warning", UiTheme.IconTrash);
            _btnClean.Click += delegate { RunCleanup(); };
            DockPanel.SetDock(_btnClean, Dock.Right);
            cp.Children.Add(_btnClean);

            StackPanel ctxt = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 12, 0) };
            _cleanupTitle = new TextBlock { Text = "Ya existe una partición temporal ANURABOOT", FontWeight = FontWeights.Bold, Foreground = UiTheme.Br(UiTheme.ColWarn) };
            _cleanupDesc = new TextBlock { Text = "Puedes recuperar los ~5,5 GB ocupados y borrar su entrada UEFI.", FontSize = 12, Foreground = UiTheme.Br(UiTheme.ColFgMuted), Margin = new Thickness(0, 2, 0, 0) };
            ctxt.Children.Add(_cleanupTitle);
            ctxt.Children.Add(_cleanupDesc);
            cp.Children.Add(ctxt);
            _cleanupBanner.Child = cp;
            Grid.SetRow(_cleanupBanner, 2);
            g.Children.Add(_cleanupBanner);

            DockPanel footer = new DockPanel { Margin = new Thickness(4, 14, 4, 0) };
            Button btnRe = UiTheme.MakeButton("Volver a analizar", "secondary", UiTheme.IconRefresh);
            btnRe.Click += delegate { RunDiagnosticsAsync(); };
            DockPanel.SetDock(btnRe, Dock.Left);
            footer.Children.Add(btnRe);

            Button btnNext = UiTheme.MakeButton("Continuar →", "primary", null);
            btnNext.MinWidth = 152;
            btnNext.HorizontalAlignment = HorizontalAlignment.Right;
            btnNext.Click += delegate { SwitchStep(1); };
            DockPanel.SetDock(btnNext, Dock.Right);
            footer.Children.Add(btnNext);
            Grid.SetRow(footer, 3);
            g.Children.Add(footer);

            return g;
        }

        private Grid BuildView2()
        {
            Grid g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            Grid modes = new Grid { Margin = new Thickness(0, 0, 0, 14) };
            modes.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            modes.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(14, GridUnitType.Pixel) });
            modes.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

            _cardNoUsb = MakeModeCard(
                "Instalar sin USB",
                "Deja espacio junto a Windows y reinicia directo al instalador. Reversible hasta que instales.",
                UiTheme.IconBolt,
                "Recomendado",
                out _radioNoUsb,
                out _radioNoUsbDot,
                out _recPill,
                out _recPillText,
                delegate { SelectMode("nousb"); },
                delegate(bool over) { _isNoUsbHovered = over; RefreshModeCardVisuals(); });
            Grid.SetColumn(_cardNoUsb, 0);

            Border unusedPill;
            TextBlock unusedPillText;
            _cardUsb = MakeModeCard(
                "Grabar en pendrive USB",
                "Escribe la imagen oficial directo al USB (UEFI y BIOS heredada) sin Ventoy ni Rufus.",
                UiTheme.IconUsb,
                null,
                out _radioUsb,
                out _radioUsbDot,
                out unusedPill,
                out unusedPillText,
                delegate { SelectMode("usb"); },
                delegate(bool over) { _isUsbHovered = over; RefreshModeCardVisuals(); });
            Grid.SetColumn(_cardUsb, 2);

            modes.Children.Add(_cardNoUsb);
            modes.Children.Add(_cardUsb);
            Grid.SetRow(modes, 0);
            g.Children.Add(modes);

            _usbPickerPanel = new StackPanel { Visibility = Visibility.Collapsed, Margin = new Thickness(0, 0, 0, 14) };
            Border usbBox = new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.Br(UiTheme.ColSurface),
                Padding = new Thickness(16, 14, 16, 16)
            };
            DockPanel usbRow = new DockPanel();
            Button btnRefreshUsb = UiTheme.MakeButton("Actualizar", "secondary", UiTheme.IconRefresh);
            btnRefreshUsb.VerticalAlignment = VerticalAlignment.Bottom;
            btnRefreshUsb.Click += delegate { RefreshUsbList(); };
            DockPanel.SetDock(btnRefreshUsb, Dock.Right);
            usbRow.Children.Add(btnRefreshUsb);

            StackPanel usbLeft = new StackPanel { Margin = new Thickness(0, 0, 12, 0) };
            usbLeft.Children.Add(new TextBlock
            {
                Text = "Pendrive de destino (se borrará todo su contenido)",
                FontWeight = FontWeights.SemiBold,
                FontSize = 12.5,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                Margin = new Thickness(0, 0, 0, 8)
            });
            _usbCombo = new ComboBox
            {
                Height = 40,
                FontSize = 13,
                Padding = new Thickness(8, 4, 8, 4)
            };
            UiTheme.ApplyDarkComboBoxStyle(_usbCombo);
            _usbCombo.SelectionChanged += delegate { UpdateStep2Summary(); };
            usbLeft.Children.Add(_usbCombo);
            usbRow.Children.Add(usbLeft);
            usbBox.Child = usbRow;
            _usbPickerPanel.Children.Add(usbBox);
            Grid.SetRow(_usbPickerPanel, 1);
            g.Children.Add(_usbPickerPanel);

            _spacePanel = BuildSpacePanel();
            Grid.SetRow(_spacePanel, 1);
            g.Children.Add(_spacePanel);

            Border isoCard = new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.Br(UiTheme.ColSurface),
                Padding = new Thickness(18, 16, 18, 16),
                Margin = new Thickness(0, 0, 0, 14)
            };
            DockPanel isoRow = new DockPanel();
            UIElement isoBadge = UiTheme.MakeIconBadge(UiTheme.IconIso, UiTheme.ColInfo, 42, 22);
            FrameworkElement isoFe = isoBadge as FrameworkElement;
            if (isoFe != null) isoFe.Margin = new Thickness(0, 0, 14, 0);
            DockPanel.SetDock(isoBadge, Dock.Left);
            isoRow.Children.Add(isoBadge);

            StackPanel isoBtns = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Button btnSha = UiTheme.MakeButton("Verificar SHA-256", "tonal", UiTheme.IconShield);
            btnSha.Margin = new Thickness(0, 0, 8, 0);
            btnSha.Click += delegate { VerifySelectedIsoShaAsync(); };
            Button btnPickIso = UiTheme.MakeButton("Elegir .iso…", "secondary", UiTheme.IconFolder);
            btnPickIso.Click += delegate { PickIsoFile(); };
            isoBtns.Children.Add(btnSha);
            isoBtns.Children.Add(btnPickIso);
            DockPanel.SetDock(isoBtns, Dock.Right);
            isoRow.Children.Add(isoBtns);

            StackPanel isoLeft = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 14, 0) };
            isoLeft.Children.Add(new TextBlock { Text = "Imagen oficial de AnuraOS (.iso)", FontWeight = FontWeights.Bold, FontSize = 14, Foreground = UiTheme.Br(UiTheme.ColFgStrong) });
            _isoPathTxt = new TextBlock { Text = "Ninguna seleccionada — elige o arrastra anuraos-*.iso aquí", FontSize = 12, Foreground = UiTheme.Br(UiTheme.ColFgMuted), Margin = new Thickness(0, 3, 0, 0), TextTrimming = TextTrimming.CharacterEllipsis };
            _isoMetaTxt = new TextBlock { Text = "También puedes arrastrar y soltar el archivo .iso en esta ventana.", FontSize = 11.5, Foreground = UiTheme.Br(UiTheme.ColInfo), Margin = new Thickness(0, 3, 0, 0), TextTrimming = TextTrimming.CharacterEllipsis };
            isoLeft.Children.Add(_isoPathTxt);
            isoLeft.Children.Add(_isoMetaTxt);
            isoRow.Children.Add(isoLeft);
            isoCard.Child = isoRow;
            Grid.SetRow(isoCard, 2);
            g.Children.Add(isoCard);

            StackPanel opts = new StackPanel { VerticalAlignment = VerticalAlignment.Top };
            _chkFastBoot = new CheckBox
            {
                Content = "Desactivar Inicio rápido de Windows temporalmente (se restaura al limpiar ANURABOOT)",
                IsChecked = true,
                Foreground = UiTheme.Br(UiTheme.ColFg),
                FontSize = 13,
                Margin = new Thickness(4, 2, 0, 12)
            };
            UiTheme.ApplyDarkCheckBoxStyle(_chkFastBoot);
            opts.Children.Add(_chkFastBoot);

            _step2WarnBox = new Border
            {
                Visibility = Visibility.Collapsed,
                CornerRadius = new CornerRadius(16),
                Background = UiTheme.Br(UiTheme.ColWarnBg),
                Padding = new Thickness(14, 12, 14, 12)
            };
            DockPanel warnDock = new DockPanel();
            _step2WarnIconHost = new ContentControl
            {
                VerticalAlignment = VerticalAlignment.Top,
                Margin = new Thickness(0, 1, 12, 0),
                Content = UiTheme.MakeIcon(UiTheme.IconAlert, UiTheme.ColWarn, 16)
            };
            DockPanel.SetDock(_step2WarnIconHost, Dock.Left);
            warnDock.Children.Add(_step2WarnIconHost);
            _step2WarnTxt = new TextBlock
            {
                Text = "",
                Foreground = UiTheme.Br(UiTheme.ColWarn),
                FontSize = 12.2,
                TextWrapping = TextWrapping.Wrap,
                LineHeight = 18.5
            };
            warnDock.Children.Add(_step2WarnTxt);
            _step2WarnBox.Child = warnDock;
            opts.Children.Add(_step2WarnBox);

            Grid.SetRow(opts, 3);
            g.Children.Add(opts);

            DockPanel footer = new DockPanel { Margin = new Thickness(0, 14, 0, 0) };
            Button btnBack = UiTheme.MakeButton("← Atrás", "secondary", null);
            btnBack.Click += delegate { SwitchStep(0); };
            DockPanel.SetDock(btnBack, Dock.Left);
            footer.Children.Add(btnBack);

            _btnStart = UiTheme.MakeButton("Preparar instalación sin USB", "primary", UiTheme.IconBolt);
            _btnStart.HorizontalAlignment = HorizontalAlignment.Right;
            _btnStart.Click += delegate { StartExecution(); };
            DockPanel.SetDock(_btnStart, Dock.Right);
            footer.Children.Add(_btnStart);
            Grid.SetRow(footer, 4);
            g.Children.Add(footer);

            return g;
        }

        private Border BuildSpacePanel()
        {
            _chkSpace = new CheckBox { Foreground = UiTheme.Br(UiTheme.ColFgStrong), FontSize = 14, FontWeight = FontWeights.Bold };
            _chkSpace.Content = "Dejar espacio en C: para AnuraOS, junto a Windows";
            UiTheme.ApplyDarkCheckBoxStyle(_chkSpace);
            _spaceValueTxt = new TextBlock { FontSize = 20, FontWeight = FontWeights.Bold, Foreground = UiTheme.Br(UiTheme.ColFgStrong), VerticalAlignment = VerticalAlignment.Center };
            DockPanel head = new DockPanel();
            DockPanel.SetDock(_spaceValueTxt, Dock.Right);
            head.Children.Add(_spaceValueTxt);
            head.Children.Add(_chkSpace);

            _spaceSlider = new Slider { Minimum = IsoOps.MinReserveGb, Maximum = IsoOps.MinReserveGb, SmallChange = 5, LargeChange = 20, TickFrequency = 5, IsSnapToTickEnabled = true, IsMoveToPointEnabled = true, Margin = new Thickness(0, 6, 0, 2) };
            System.Windows.Automation.AutomationProperties.SetName(_spaceSlider, "Espacio para AnuraOS en GB");
            UiTheme.ApplyDarkSliderStyle(_spaceSlider);
            _spaceHintTxt = new TextBlock { FontSize = 12, Foreground = UiTheme.Br(UiTheme.ColFgMuted), TextWrapping = TextWrapping.Wrap, LineHeight = 17 };

            _chkSpace.Click += delegate { _spaceTouched = true; RefreshSpaceText(); UpdateStep2Summary(); };
            _spaceSlider.ValueChanged += delegate { if (!_spaceUpdating) { _spaceTouched = true; RefreshSpaceText(); } };

            StackPanel box = new StackPanel();
            box.Children.Add(head);
            box.Children.Add(_spaceSlider);
            box.Children.Add(_spaceHintTxt);
            return new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.Br(UiTheme.ColSurface),
                Padding = new Thickness(18, 14, 18, 14),
                Margin = new Thickness(0, 0, 0, 14),
                Child = box
            };
        }

        private int SpaceMaxGb() { return _diag == null ? 0 : Math.Min(IsoOps.MaxReserveGb(_diag.CDriveFreeGb), _spaceCapGb); }

        private int SelectedReserveGb() { return _chkSpace.IsChecked == true ? (int)Math.Round(_spaceSlider.Value) : 0; }

        private void RefreshSpacePanel()
        {
            int max = SpaceMaxGb();
            bool fits = max >= IsoOps.MinReserveGb;
            bool ready = _freeExtentMb >= IsoOps.MinReserveGb * 1024L;
            int wanted = _spaceTouched ? (int)Math.Round(_spaceSlider.Value) : (_preReserve > 0 ? _preReserve : Math.Min(100, max));
            bool on = _spaceTouched ? _chkSpace.IsChecked == true : (_preReserve >= 0 ? _preReserve > 0 : !ready);
            _spaceUpdating = true;
            _spaceSlider.Maximum = fits ? max : IsoOps.MinReserveGb;
            _spaceSlider.Value = Math.Max(IsoOps.MinReserveGb, Math.Min(wanted, _spaceSlider.Maximum));
            _chkSpace.IsEnabled = fits;
            _chkSpace.IsChecked = fits && on;
            _spaceUpdating = false;
            RefreshSpaceText();
        }

        private void RefreshSpaceText()
        {
            int gb = SelectedReserveGb();
            _spaceSlider.Visibility = gb > 0 ? Visibility.Visible : Visibility.Collapsed;
            _spaceValueTxt.Text = gb > 0 ? gb + " GB" : "";
            if (_diag == null) return;
            if (SpaceMaxGb() == 0)
                _spaceHintTxt.Text = _freeExtentMb >= IsoOps.MinReserveGb * 1024L
                    ? string.Format("El disco ya tiene {0} GB sin asignar: AnuraOS se instalará ahí.", _freeExtentMb / 1024)
                    : string.Format("C: tiene {0:0} GB libres y harían falta {1}: {2} para AnuraOS y el resto para que Windows siga funcionando bien.",
                        _diag.CDriveFreeGb, (int)Math.Ceiling(IsoOps.MinReserveGb + IsoOps.WindowsBreathingGb + IsoOps.TempPartitionMb / 1024.0), IsoOps.MinReserveGb);
            else if (gb > 0)
                _spaceHintTxt.Text = string.Format("Windows conserva todos tus archivos y {0:0} GB libres. Haz antes una copia de seguridad de lo importante.",
                    _diag.CDriveFreeGb - gb - IsoOps.TempPartitionMb / 1024.0);
            else
                _spaceHintTxt.Text = _freeExtentMb >= IsoOps.MinReserveGb * 1024L
                    ? string.Format("El disco ya tiene {0} GB sin asignar: AnuraOS se instalará ahí y no hace falta quitarle más a C:.", _freeExtentMb / 1024)
                    : "Márcalo para instalar AnuraOS junto a Windows. Sin espacio reservado solo podrás usar otro disco o reemplazar Windows.";
        }

        private Grid BuildView3()
        {
            Grid g = new Grid();
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            g.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            g.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            _progCard = new Border
            {
                CornerRadius = new CornerRadius(20),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                Padding = new Thickness(20, 18, 20, 20),
                Margin = new Thickness(0, 0, 0, 14)
            };
            StackPanel ps = new StackPanel();

            DockPanel titleRow = new DockPanel();
            _progPctTxt = new TextBlock
            {
                Text = "0 %",
                FontSize = 22,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColOnTonal),
                VerticalAlignment = VerticalAlignment.Center
            };
            DockPanel.SetDock(_progPctTxt, Dock.Right);
            titleRow.Children.Add(_progPctTxt);

            StackPanel titleLeft = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            _progDot = new Ellipse
            {
                Width = 10,
                Height = 10,
                Fill = UiTheme.Br(UiTheme.ColAccent),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 10, 0)
            };
            _progTitle = new TextBlock
            {
                Text = "Listo para comenzar",
                FontSize = 16.5,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                VerticalAlignment = VerticalAlignment.Center
            };
            titleLeft.Children.Add(_progDot);
            titleLeft.Children.Add(_progTitle);
            titleRow.Children.Add(titleLeft);
            ps.Children.Add(titleRow);

            _progSub = new TextBlock
            {
                Text = "",
                FontSize = 12.5,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                Margin = new Thickness(0, 5, 0, 16),
                TextWrapping = TextWrapping.Wrap
            };
            ps.Children.Add(_progSub);

            _progTrack = new Border
            {
                Height = 12,
                CornerRadius = new CornerRadius(6),
                Background = UiTheme.Br(UiTheme.ColSurfaceHigh),
                ClipToBounds = true
            };
            Grid barGrid = new Grid { ClipToBounds = true };
            _progFill = new Border
            {
                Height = 12,
                Width = 0,
                CornerRadius = new CornerRadius(6),
                HorizontalAlignment = HorizontalAlignment.Left,
                Background = UiTheme.ProgressFillBrush()
            };
            LinearGradientBrush shimmerBrush = new LinearGradientBrush();
            shimmerBrush.StartPoint = new Point(0, 0.5);
            shimmerBrush.EndPoint = new Point(1, 0.5);
            shimmerBrush.GradientStops.Add(new GradientStop(Color.FromArgb(0, 255, 255, 255), 0.0));
            shimmerBrush.GradientStops.Add(new GradientStop(Color.FromArgb(72, 255, 255, 255), 0.5));
            shimmerBrush.GradientStops.Add(new GradientStop(Color.FromArgb(0, 255, 255, 255), 1.0));
            shimmerBrush.Freeze();
            _progShimmer = new Border
            {
                Width = 120,
                Height = 12,
                HorizontalAlignment = HorizontalAlignment.Left,
                Background = shimmerBrush,
                Visibility = Visibility.Collapsed,
                RenderTransform = new TranslateTransform(-120, 0)
            };
            barGrid.Children.Add(_progFill);
            barGrid.Children.Add(_progShimmer);
            _progTrack.Child = barGrid;
            _progTrack.SizeChanged += delegate { UpdateProgressBar(_lastPct, false); };
            ps.Children.Add(_progTrack);

            _progCard.Child = ps;
            Grid.SetRow(_progCard, 0);
            g.Children.Add(_progCard);

            Border logFrame = new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.Br(UiTheme.ColBgDeep)
            };
            Grid logGrid = new Grid();
            logGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            logGrid.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });

            Border logHeader = new Border
            {
                Background = UiTheme.Br(UiTheme.ColSurface),
                CornerRadius = new CornerRadius(18, 18, 0, 0),
                Padding = new Thickness(16, 8, 10, 8)
            };
            DockPanel lhDock = new DockPanel();
            _btnCopyLog = UiTheme.MakeButton("Copiar registro", "secondary", UiTheme.IconCopy);
            _btnCopyLog.MinHeight = 30;
            _btnCopyLog.Padding = new Thickness(12, 4, 12, 4);
            _btnCopyLog.FontSize = 11.5;
            _btnCopyLog.Click += delegate { CopyLogToClipboard(); };
            DockPanel.SetDock(_btnCopyLog, Dock.Right);
            lhDock.Children.Add(_btnCopyLog);
            lhDock.Children.Add(new TextBlock
            {
                Text = "REGISTRO EN VIVO",
                FontSize = 11,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                VerticalAlignment = VerticalAlignment.Center
            });
            logHeader.Child = lhDock;
            Grid.SetRow(logHeader, 0);
            logGrid.Children.Add(logHeader);

            _logBox = new TextBox
            {
                IsReadOnly = true,
                VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
                TextWrapping = TextWrapping.Wrap,
                Background = Brushes.Transparent,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                BorderThickness = new Thickness(0),
                Padding = new Thickness(16, 12, 16, 12),
                FontFamily = new FontFamily("Cascadia Mono, Consolas"),
                FontSize = 12
            };
            Grid.SetRow(_logBox, 1);
            logGrid.Children.Add(_logBox);
            logFrame.Child = logGrid;
            Grid.SetRow(logFrame, 1);
            g.Children.Add(logFrame);

            DockPanel footer = new DockPanel { Margin = new Thickness(0, 14, 0, 0) };
            _btnCancel = UiTheme.MakeButton("Cancelar", "secondary", null);
            _btnCancel.Click += delegate { if (_cts != null) _cts.Cancel(); };
            DockPanel.SetDock(_btnCancel, Dock.Left);
            footer.Children.Add(_btnCancel);

            StackPanel rightDone = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
            _btnDoneBack = UiTheme.MakeButton("Volver", "secondary", null);
            _btnDoneBack.Visibility = Visibility.Collapsed;
            _btnDoneBack.Margin = new Thickness(0, 0, 8, 0);
            _btnDoneBack.Click += delegate { SwitchStep(1); };
            _btnRebootNow = UiTheme.MakeButton("Reiniciar ahora para instalar", "primary", UiTheme.IconPower);
            _btnRebootNow.Visibility = Visibility.Collapsed;
            _btnRebootNow.Click += delegate
            {
                MessageBoxResult r = MessageBox.Show(
                    "Windows se reiniciará ahora y abrirá directamente el menú de arranque de AnuraOS.\n\n¿Guardar y reiniciar?",
                    "Reiniciar ahora",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Question);
                if (r == MessageBoxResult.Yes)
                {
                    Process.Start(new ProcessStartInfo { FileName = "shutdown.exe", Arguments = "/r /t 2", UseShellExecute = false, CreateNoWindow = true });
                    Close();
                }
            };
            rightDone.Children.Add(_btnDoneBack);
            rightDone.Children.Add(_btnRebootNow);
            DockPanel.SetDock(rightDone, Dock.Right);
            footer.Children.Add(rightDone);
            Grid.SetRow(footer, 2);
            g.Children.Add(footer);

            return g;
        }

        private Border MakeModeCard(
            string title,
            string desc,
            string iconData,
            string badgeText,
            out Border radioOuter,
            out Ellipse radioDot,
            out Border pillRef,
            out TextBlock pillTextRef,
            RoutedEventHandler onClick,
            Action<bool> onHover)
        {
            pillRef = null;
            pillTextRef = null;

            Border card = new Border
            {
                CornerRadius = new CornerRadius(20),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                Padding = new Thickness(18, 16, 18, 16),
                Cursor = Cursors.Hand
            };

            DockPanel layout = new DockPanel();
            Border iconBadge = UiTheme.MakeIconBadge(iconData, UiTheme.ColOnTonal, 42, 20);
            iconBadge.VerticalAlignment = VerticalAlignment.Top;
            iconBadge.Margin = new Thickness(0, 2, 14, 0);
            DockPanel.SetDock(iconBadge, Dock.Left);
            layout.Children.Add(iconBadge);

            StackPanel body = new StackPanel();
            DockPanel topRow = new DockPanel();

            radioOuter = new Border
            {
                Width = 20,
                Height = 20,
                CornerRadius = new CornerRadius(10),
                Background = UiTheme.MutableBr(UiTheme.ColSurfaceHigh),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(10, 0, 0, 0)
            };
            radioDot = new Ellipse
            {
                Width = 10,
                Height = 10,
                Fill = UiTheme.Br(UiTheme.ColAccent),
                HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center,
                Visibility = Visibility.Collapsed
            };
            radioOuter.Child = radioDot;
            DockPanel.SetDock(radioOuter, Dock.Right);
            topRow.Children.Add(radioOuter);

            WrapPanel titleWrap = new WrapPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            titleWrap.Children.Add(new TextBlock
            {
                Text = title,
                FontSize = 14.5,
                FontWeight = FontWeights.Bold,
                Foreground = UiTheme.Br(UiTheme.ColFgStrong),
                VerticalAlignment = VerticalAlignment.Center,
                TextWrapping = TextWrapping.Wrap,
                Margin = new Thickness(0, 0, 8, 0)
            });
            if (!string.IsNullOrEmpty(badgeText))
            {
                pillTextRef = new TextBlock
                {
                    Text = badgeText,
                    FontSize = 10.5,
                    FontWeight = FontWeights.SemiBold,
                    Foreground = UiTheme.Br(UiTheme.ColOnTonal)
                };
                pillRef = new Border
                {
                    CornerRadius = new CornerRadius(10),
                    Background = UiTheme.Br(Color.FromRgb(0x27, 0x43, 0x75)),
                    Padding = new Thickness(8, 2, 8, 2),
                    VerticalAlignment = VerticalAlignment.Center,
                    Child = pillTextRef
                };
                titleWrap.Children.Add(pillRef);
            }
            topRow.Children.Add(titleWrap);
            body.Children.Add(topRow);

            body.Children.Add(new TextBlock
            {
                Text = desc,
                FontSize = 12,
                Foreground = UiTheme.Br(UiTheme.ColFgMuted),
                TextWrapping = TextWrapping.Wrap,
                LineHeight = 17.5,
                Margin = new Thickness(0, 6, 0, 0)
            });

            layout.Children.Add(body);
            card.Child = layout;
            card.MouseLeftButtonUp += delegate(object s, MouseButtonEventArgs e) { onClick(s, e); };
            card.MouseEnter += delegate { onHover(true); };
            card.MouseLeave += delegate { onHover(false); };
            return card;
        }

        private static void SetOrAnimateBackground(Border b, Color target, int ms, bool animate)
        {
            if (b == null) return;
            if (!animate)
            {
                b.Background = UiTheme.MutableBr(target);
                return;
            }
            UiAnim.AnimateBackground(b, target, ms);
        }

        private void RefreshModeCardVisuals()
        {
            bool noUsb = _selectedMode == "nousb";
            bool anim = IsLoaded;
            SetOrAnimateBackground(_cardNoUsb, noUsb ? UiTheme.ColTonal : (_isNoUsbHovered ? UiTheme.ColSurfaceHigh : UiTheme.ColSurface), 150, anim);
            SetOrAnimateBackground(_radioNoUsb, noUsb ? UiTheme.ColOnTonal : UiTheme.ColSurfaceHigh, 150, anim);
            _radioNoUsbDot.Visibility = noUsb ? Visibility.Visible : Visibility.Collapsed;

            if (_recPill != null)
                _recPill.Background = UiTheme.Br(noUsb ? Color.FromRgb(0x27, 0x43, 0x75) : UiTheme.ColSurfaceHigh);
            if (_recPillText != null)
                _recPillText.Foreground = UiTheme.Br(noUsb ? UiTheme.ColOnTonal : UiTheme.ColFgMuted);

            SetOrAnimateBackground(_cardUsb, !noUsb ? UiTheme.ColTonal : (_isUsbHovered ? UiTheme.ColSurfaceHigh : UiTheme.ColSurface), 150, anim);
            SetOrAnimateBackground(_radioUsb, !noUsb ? UiTheme.ColOnTonal : UiTheme.ColSurfaceHigh, 150, anim);
            _radioUsbDot.Visibility = !noUsb ? Visibility.Visible : Visibility.Collapsed;
        }

        public void SwitchStep(int step)
        {
            int prev = _currentStep;
            _currentStep = step;
            bool anim = IsLoaded;

            _view1.Visibility = step == 0 ? Visibility.Visible : Visibility.Collapsed;
            _view2.Visibility = step == 1 ? Visibility.Visible : Visibility.Collapsed;
            _view3.Visibility = step == 2 ? Visibility.Visible : Visibility.Collapsed;

            for (int i = 0; i < 3; i++)
            {
                bool active = i == step;
                bool done = i < step;

                Color circleBg = active ? UiTheme.ColAccentFill : (done ? UiTheme.ColTonal : UiTheme.ColSurfaceHigh);
                SetOrAnimateBackground(_stepCircles[i], circleBg, 180, anim);

                if (done)
                {
                    _stepCircles[i].Child = UiTheme.MakeIcon(UiTheme.IconCheck, UiTheme.ColOnTonal, 14);
                }
                else
                {
                    _stepCircles[i].Child = new TextBlock
                    {
                        Text = (i + 1).ToString(),
                        FontSize = 12,
                        FontWeight = FontWeights.Bold,
                        Foreground = UiTheme.Br(active ? Colors.White : UiTheme.ColFgMuted),
                        HorizontalAlignment = HorizontalAlignment.Center,
                        VerticalAlignment = VerticalAlignment.Center
                    };
                }

                _stepLabels[i].Foreground = UiTheme.Br(active ? UiTheme.ColFgStrong : (done ? UiTheme.ColOnTonal : UiTheme.ColFgMuted));
                _stepLabels[i].FontWeight = active ? FontWeights.Bold : FontWeights.SemiBold;
            }

            for (int c = 0; c < 2; c++)
                SetOrAnimateBackground(_stepConnectors[c], c < step ? UiTheme.ColAccentFill : UiTheme.ColSurfaceHigh, 220, anim);

            if (anim && prev >= 0 && prev != step)
            {
                UIElement target = step == 0 ? (UIElement)_view1 : (step == 1 ? (UIElement)_view2 : _view3);
                double fromX = step > prev ? 24.0 : -24.0;
                UiAnim.FadeSlideIn(target, fromX, 0, 220, 0);
                UiAnim.EmblemBounce(_logoBox);
            }
        }

        // Cerrar a mitad de una operación dejaba C: reducido o el pendrive a medio grabar, sin deshacer nada
        private bool _closeAllowed;
        protected override void OnClosing(System.ComponentModel.CancelEventArgs e)
        {
            if (_busy && !_closeAllowed)
            {
                e.Cancel = true;
                MessageBox.Show(
                    "El asistente todavía está trabajando con el disco. Espera a que termine o pulsa «Cancelar» si está disponible, y ciérralo después.",
                    "Operación en curso", MessageBoxButton.OK, MessageBoxImage.Information);
            }
            base.OnClosing(e);
        }

        private void OnWindowLoaded()
        {
            UiAnim.StartPulse(_logoGlow, 0.25, 0.65, 2.8, 2);
            UiAnim.FadeSlideIn(_rootGrid, 0, 12, 260, 0);

            AutoDetectIso();
            if (!string.IsNullOrEmpty(_preMode))
                SelectMode(_preMode);
            else
                SelectMode("nousb");

            RunDiagnosticsAsync();
        }

        private async void RunDiagnosticsAsync()
        {
            _diagBadge.Text = "Analizando tu PC…";
            _diagBadge.Foreground = UiTheme.Br(UiTheme.ColFgMuted);
            _diagDot.Fill = UiTheme.Br(UiTheme.ColWarn);
            UiAnim.StartPulse(_diagDot, 0.35, 1.0, 0.7);

            PcDiagnostics d = await NativeWin32.RunDiagnosticCheckAsync();
            ApplyDiagnostics(d);

            if (ResumeAfterReboot && !_resumeHandled && !_busy)
            {
                _resumeHandled = true;
                UpdateStep2Summary();
                if (_btnStart.IsEnabled)
                {
                    SwitchStep(1);
                    StartExecution();
                }
                else
                {
                    await IsoOps.RestoreFreedUpSettingsAsync(AppendLog);
                    SwitchStep(1);
                    bool isoMissing = string.IsNullOrEmpty(_selectedIsoPath) || !File.Exists(_selectedIsoPath);
                    MessageBox.Show(
                        (isoMissing
                            ? "No se encontró la ISO de AnuraOS" + (string.IsNullOrEmpty(_preIso) ? "" : " en:\n" + _preIso) + "\n\nElige la ISO de nuevo y pulsa «Preparar instalación sin USB»."
                            : "No se pudo continuar la preparación tras el reinicio: revisa los avisos de esta pantalla.") +
                        "\n\nLa hibernación y la memoria virtual se dejaron como estaban.",
                        "Continuar instalación",
                        MessageBoxButton.OK,
                        MessageBoxImage.Warning);
                }
            }
        }

        public bool ResumeAfterReboot;
        private bool _resumeHandled;
        private bool _resumeConfirmUsed;

        // Windows ya dijo cuánto deja quitar: el control no vuelve a ofrecer más que eso.
        private void CapSpace(long availableMb)
        {
            int gb = (int)Math.Max(0, (availableMb - IsoOps.TempPartitionMb) / 1024 / 5 * 5);
            _spaceCapGb = gb >= IsoOps.MinReserveGb ? gb : 0;
        }

        private static string SmallerReserveHint(ShrinkSpaceException sx)
        {
            long gb = (sx.AvailableMb - IsoOps.TempPartitionMb) / 1024 / 5 * 5;
            return sx.NeededMb > IsoOps.RequiredShrinkMb && gb >= IsoOps.MinReserveGb ? "También puedes volver y elegir hasta " + gb + " GB para AnuraOS." : "";
        }

        private bool AskAutoFreeUp(ShrinkSpaceException sx)
        {
            MessageBoxResult r = MessageBox.Show(
                string.Format(
                    "Windows solo puede quitarle {0} MB a C: y hacen falta {1} MB.\n" +
                    "No es falta de espacio: hay archivos de sistema fijos cerca del final del disco.\n\n" +
                    "El asistente puede arreglarlo solo:\n\n" +
                    "• Apagar la hibernación (se vuelve a activar al terminar).\n" +
                    "• Borrar los puntos de restauración de C: (no se pueden recuperar).\n" +
                    "• Si aún no alcanza, desactivar un rato la memoria virtual de C: y reiniciar el PC. " +
                    "Tras el reinicio el asistente se abre solo y sigue; la memoria virtual se reactiva al terminar.\n\n" +
                    "Tus archivos personales no se tocan. Guarda tu trabajo abierto por si hace falta reiniciar.\n\n" +
                    "{2}¿Dejar que el asistente lo arregle?",
                    sx.AvailableMb, sx.NeededMb, SmallerReserveHint(sx) == "" ? "" : SmallerReserveHint(sx) + "\n\n"),
                "Liberar espacio en C:",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning);
            return r == MessageBoxResult.Yes;
        }

        private static string FinalShrinkError(ShrinkSpaceException sx)
        {
            return "Aun después de liberar la hibernación, los puntos de restauración y la memoria virtual, Windows solo puede quitarle " +
                   sx.AvailableMb + " MB a C: (hacen falta " + sx.NeededMb + " MB). Lo más probable es que la tabla de archivos de NTFS (MFT) " +
                   "esté al final del disco y Windows no la puede mover. " + (SmallerReserveHint(sx) == "" ? "Usa el modo «Grabar en pendrive USB»." : SmallerReserveHint(sx)) + " " +
                   "La hibernación y la memoria virtual se dejaron como estaban.";
        }

        public void ApplyDiagnostics(PcDiagnostics d)
        {
            if (d == null) return;
            _diag = d;

            UiAnim.StopPulse(_diagDot, 1.0);
            _diagDot.Fill = UiTheme.Br(UiTheme.ColSuccess);
            _diagBadge.Text = string.Format("PC verificado en {0} ms", d.CheckDurationMs);
            _diagBadge.Foreground = UiTheme.Br(UiTheme.ColFgStrong);

            bool noUsbBlocked = d.FirmwareType != "UEFI" || d.BitLockerState == "Activo" || d.SecureBootEnabled == true || d.CDriveFreeGb < 12 || d.HasTempPartition;
            Color rbAccent = d.RamGb < 3.8 ? UiTheme.ColErr : (noUsbBlocked ? UiTheme.ColWarn : UiTheme.ColSuccess);
            Color rbBg = d.RamGb < 3.8 ? UiTheme.ColErrBg : (noUsbBlocked ? UiTheme.ColWarnBg : UiTheme.ColSuccessBg);
            SetOrAnimateBackground(_readinessBanner, rbBg, 200, IsLoaded);
            _readinessIconHost.Content = UiTheme.MakeIconBadge(noUsbBlocked ? UiTheme.IconUsb : UiTheme.IconCheck, rbAccent, 40, 20);

            string tempLabel = CurrentTempLabel();
            if (d.RamGb < 3.8)
            {
                _readinessTitle.Text = "Memoria RAM por debajo del mínimo recomendado (4 GB)";
                _readinessSub.Text = "AnuraOS funciona mejor desde 4 GB de RAM; puedes preparar un pendrive USB para probar primero en vivo.";
            }
            else if (!noUsbBlocked)
            {
                _readinessTitle.Text = "Tu PC está listo para instalar AnuraOS sin USB o con pendrive";
                _readinessSub.Text = string.Format("UEFI verificado, {0:0.0} GB libres en C: y sin bloqueos de cifrado ni Secure Boot.", d.CDriveFreeGb);
            }
            else if (d.HasTempPartition)
            {
                _readinessTitle.Text = "Ya preparaste el arranque sin USB (" + tempLabel + " en " + d.TempDriveLetter + ":)";
                _readinessSub.Text = "Reinicia para entrar al instalador, o límpiala abajo antes de volver a prepararla.";
            }
            else if (d.SecureBootEnabled == true)
            {
                _readinessTitle.Text = "Secure Boot activo — usa pendrive USB o desactívalo en BIOS/UEFI";
                _readinessSub.Text = "El arranque único sin USB fallaría con Secure Boot activo. Tras instalar podrás reactivarlo con sbctl.";
            }
            else
            {
                _readinessTitle.Text = "Modo pendrive USB recomendado para este equipo";
                _readinessSub.Text = "Algunos requisitos del modo directo sin USB no están disponibles; grabar un USB funciona en UEFI y BIOS.";
            }

            _diagCardsGrid.Children.Clear();
            Border[] cards = new Border[]
            {
                MakeDiagCard(UiTheme.IconRam, "Memoria RAM", string.Format("{0:0.0} GB (64 bits)", d.RamGb), d.RamGb >= 3.8 ? UiTheme.ColSuccess : UiTheme.ColErr, d.RamGb >= 3.8 ? "Apta para AnuraOS" : "Mínimo recomendado: 4 GB"),
                MakeDiagCard(UiTheme.IconDisk, "Espacio libre en C:", string.Format("{0:0.0} GB libres de {1:0.0} GB", d.CDriveFreeGb, d.CDriveTotalGb), d.CDriveFreeGb >= 12 ? UiTheme.ColSuccess : UiTheme.ColWarn, d.CDriveFreeGb >= 12 ? "Suficiente para arranque sin USB o USB" : "Se recomiendan 12+ GB libres para sin USB"),
                MakeDiagCard(UiTheme.IconChip, "Firmware de arranque", d.FirmwareType, d.FirmwareType == "UEFI" ? UiTheme.ColSuccess : UiTheme.ColWarn, d.FirmwareType == "UEFI" ? "Compatible con instalación directa sin USB" : "PC en BIOS: usa pendrive USB"),
                MakeDiagCard(UiTheme.IconShield, "Secure Boot", d.SecureBootEnabled.HasValue ? (d.SecureBootEnabled.Value ? "Activo" : "Desactivado") : "No aplica", d.SecureBootEnabled == true ? UiTheme.ColErr : UiTheme.ColSuccess, d.SecureBootEnabled == true ? "Bloquea el modo sin USB: desactívalo en BIOS/UEFI" : "Listo para arrancar el instalador"),
                MakeDiagCard(UiTheme.IconLock, "BitLocker en C:", d.BitLockerState, d.BitLockerState == "Activo" ? UiTheme.ColErr : UiTheme.ColSuccess, d.BitLockerState == "Activo" ? "Suspéndelo antes de achicar C:" : "Sin bloqueo de cifrado"),
                MakeDiagCard(UiTheme.IconBolt, "Inicio rápido (hiberboot)", d.FastStartupEnabled ? "Activo" : "Apagado", d.FastStartupEnabled ? UiTheme.ColWarn : UiTheme.ColSuccess, d.FastStartupEnabled ? "Se desactiva y restaura automáticamente" : "NTFS limpio para Linux")
            };

            for (int i = 0; i < cards.Length; i++)
            {
                _diagCardsGrid.Children.Add(cards[i]);
                if (IsLoaded)
                    UiAnim.FadeSlideIn(cards[i], 0, 10, 200, i * 40);
            }

            _cleanupBanner.Visibility = d.HasTempPartition ? Visibility.Visible : Visibility.Collapsed;
            if (d.HasTempPartition)
            {
                _cleanupTitle.Text = "Ya existe una partición temporal " + tempLabel;
                _cleanupDesc.Text = string.Format("Detectada en {0}: — Límpiala cuando termines de instalar: C: recupera los ~5,5 GB. Si no instalaste AnuraOS, recupera también lo que le reservaste.", d.TempDriveLetter);
                UiTheme.SetButtonContent(_btnClean, "Limpiar " + tempLabel, UiTheme.IconTrash);
            }

            _freeExtentMb = NativeWin32.LargestFreeExtentMb("C");
            RefreshSpacePanel();
            PopulateUsbCombo(d.UsbDrives);

            if (string.IsNullOrEmpty(_preMode) && (d.FirmwareType != "UEFI" || d.BitLockerState == "Activo" || d.SecureBootEnabled == true))
                SelectMode("usb");
            else
                UpdateStep2Summary();

            if (IsLoaded)
                UiAnim.EmblemBounce(_logoBox);
        }

        private Border MakeDiagCard(string iconData, string title, string value, Color accent, string hint)
        {
            Border b = new Border
            {
                CornerRadius = new CornerRadius(18),
                Background = UiTheme.MutableBr(UiTheme.ColSurface),
                Padding = new Thickness(16, 15, 16, 15),
                Margin = new Thickness(5)
            };

            b.MouseEnter += delegate { UiAnim.AnimateBackground(b, UiTheme.ColSurfaceHigh, 140); };
            b.MouseLeave += delegate { UiAnim.AnimateBackground(b, UiTheme.ColSurface, 160); };

            DockPanel row = new DockPanel();
            Border iconBadge = UiTheme.MakeIconBadge(iconData, accent, 40, 19);
            iconBadge.Margin = new Thickness(0, 0, 14, 0);
            DockPanel.SetDock(iconBadge, Dock.Left);
            row.Children.Add(iconBadge);

            StackPanel sp = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            DockPanel top = new DockPanel();
            Border dot = new Border
            {
                Width = 8,
                Height = 8,
                CornerRadius = new CornerRadius(4),
                Background = UiTheme.Br(accent),
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(6, 0, 0, 0)
            };
            DockPanel.SetDock(dot, Dock.Right);
            top.Children.Add(dot);
            top.Children.Add(new TextBlock { Text = title, FontSize = 11.5, Foreground = UiTheme.Br(UiTheme.ColFgMuted) });
            sp.Children.Add(top);
            sp.Children.Add(new TextBlock { Text = value, FontSize = 15.5, FontWeight = FontWeights.Bold, Foreground = UiTheme.Br(UiTheme.ColFgStrong), Margin = new Thickness(0, 2, 0, 3) });
            sp.Children.Add(new TextBlock { Text = hint, FontSize = 11.5, Foreground = UiTheme.Br(UiTheme.ColFgMuted), TextTrimming = TextTrimming.CharacterEllipsis });
            row.Children.Add(sp);

            b.Child = row;
            return b;
        }

        private void PopulateUsbCombo(List<UsbDriveInfo> list)
        {
            _usbCombo.Items.Clear();
            foreach (UsbDriveInfo u in list)
                _usbCombo.Items.Add(u);
            _usbCombo.DisplayMemberPath = "DisplayText";
            if (_usbCombo.Items.Count > 0) _usbCombo.SelectedIndex = 0;
        }

        private void RefreshUsbList()
        {
            List<UsbDriveInfo> list = NativeWin32.EnumerateUsbDrives();
            PopulateUsbCombo(list);
            UpdateStep2Summary();
        }

        public void SelectMode(string mode)
        {
            _selectedMode = mode == "usb" ? "usb" : "nousb";
            bool noUsb = _selectedMode == "nousb";

            RefreshModeCardVisuals();

            bool showingUsb = !noUsb;
            bool wasVisible = _usbPickerPanel.Visibility == Visibility.Visible;
            _usbPickerPanel.Visibility = showingUsb ? Visibility.Visible : Visibility.Collapsed;
            if (showingUsb && !wasVisible && IsLoaded)
                UiAnim.FadeSlideIn(_usbPickerPanel, 0, -8, 190, 0);

            _spacePanel.Visibility = noUsb ? Visibility.Visible : Visibility.Collapsed;
            _chkFastBoot.Visibility = noUsb ? Visibility.Visible : Visibility.Collapsed;
            UiTheme.SetButtonContent(_btnStart, noUsb ? "Preparar instalación sin USB" : "Grabar USB ahora", noUsb ? UiTheme.IconBolt : UiTheme.IconUsb);
            UpdateStep2Summary();
        }

        private void AutoDetectIso()
        {
            if (!string.IsNullOrEmpty(_preIso) && File.Exists(_preIso))
            {
                SetIso(_preIso);
                return;
            }
            string[] dirs =
            {
                AppDomain.CurrentDomain.BaseDirectory,
                System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads")
            };
            string[] patterns = { "anuraos-*.iso", "ranitaxos-v2-*.iso", "ranitaxos-*.iso" };
            foreach (string dir in dirs)
            {
                try
                {
                    if (!Directory.Exists(dir)) continue;
                    List<FileInfo> candidates = new List<FileInfo>();
                    foreach (string pat in patterns)
                    {
                        foreach (string file in Directory.GetFiles(dir, pat))
                            candidates.Add(new FileInfo(file));
                    }
                    if (candidates.Count == 0) continue;

                    FileInfo best = candidates
                        .OrderBy(f => f.Name.IndexOf("-test-", StringComparison.OrdinalIgnoreCase) >= 0 ? 1 : 0)
                        .ThenByDescending(f => f.LastWriteTimeUtc)
                        .First();
                    SetIso(best.FullName);
                    return;
                }
                catch { }
            }
        }

        private void PickIsoFile()
        {
            OpenFileDialog dlg = new OpenFileDialog
            {
                Title = "Elegir imagen ISO de AnuraOS",
                Filter = "Imágenes ISO (*.iso)|*.iso|Todos los archivos (*.*)|*.*"
            };
            if (dlg.ShowDialog(this) == true)
                SetIso(dlg.FileName);
        }

        public void SetIso(string path)
        {
            _selectedIsoPath = path;
            FileInfo fi = new FileInfo(path);
            _isoPathTxt.Text = path;
            _isoPathTxt.Foreground = UiTheme.Br(UiTheme.ColFgStrong);
            _isoMetaTxt.Text = fi.Exists ? string.Format("Tamaño: {0:0.00} GiB ({1})", fi.Length / (1024.0 * 1024.0 * 1024.0), fi.Name) : "";
            _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColSuccess);
            UpdateStep2Summary();
        }

        private void OnWindowDragOver(object sender, DragEventArgs e)
        {
            string iso = ExtractDroppedIsoPath(e.Data);
            if (!string.IsNullOrEmpty(iso) && !_busy)
            {
                e.Effects = DragDropEffects.Copy;
                e.Handled = true;
                if (_dropOverlay.Visibility != Visibility.Visible)
                {
                    _dropOverlay.Visibility = Visibility.Visible;
                    UiAnim.FadeSlideIn(_dropOverlay, 0, 0, 140, 0);
                }
            }
            else
            {
                e.Effects = DragDropEffects.None;
                e.Handled = true;
            }
        }

        private void OnWindowDragLeave(object sender, DragEventArgs e)
        {
            _dropOverlay.Visibility = Visibility.Collapsed;
        }

        private void OnWindowDrop(object sender, DragEventArgs e)
        {
            _dropOverlay.Visibility = Visibility.Collapsed;
            if (_busy) return;
            string iso = ExtractDroppedIsoPath(e.Data);
            if (!string.IsNullOrEmpty(iso))
            {
                SetIso(iso);
                if (_currentStep == 0)
                    SwitchStep(1);
                UiAnim.EmblemBounce(_logoBox);
            }
        }

        private static string ExtractDroppedIsoPath(IDataObject data)
        {
            if (data == null || !data.GetDataPresent(DataFormats.FileDrop)) return null;
            string[] files = data.GetData(DataFormats.FileDrop) as string[];
            if (files == null || files.Length == 0) return null;
            foreach (string f in files)
            {
                if (!string.IsNullOrEmpty(f) && f.EndsWith(".iso", StringComparison.OrdinalIgnoreCase) && File.Exists(f))
                    return f;
            }
            return null;
        }

        private async void VerifySelectedIsoShaAsync()
        {
            if (string.IsNullOrEmpty(_selectedIsoPath) || !File.Exists(_selectedIsoPath))
            {
                MessageBox.Show("Elige primero un archivo .iso.", "Verificar SHA-256", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            _isoMetaTxt.Text = "Calculando SHA-256…";
            _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColFgMuted);
            try
            {
                CancellationTokenSource cts = new CancellationTokenSource();
                string sha = await IsoOps.ComputeSha256Async(_selectedIsoPath, delegate(double pct)
                {
                    Dispatcher.BeginInvoke(new Action(delegate { _isoMetaTxt.Text = string.Format("Calculando SHA-256… {0:0} %", pct); }));
                }, cts.Token);

                string sidecar = _selectedIsoPath + ".sha256";
                if (File.Exists(sidecar))
                {
                    string[] parts = File.ReadAllText(sidecar).Split(new[] { ' ', '\t', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
                    if (parts.Length == 0)
                    {
                        _isoMetaTxt.Text = "SHA-256 calculado (el archivo .sha256 está vacío): " + sha.Substring(0, 16) + "…";
                        _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColWarn);
                        return;
                    }
                    string expected = parts[0].ToLowerInvariant();
                    bool match = string.Equals(sha, expected, StringComparison.OrdinalIgnoreCase);
                    _isoMetaTxt.Text = match ? "SHA-256 verificado (coincide con .sha256): " + sha.Substring(0, 16) + "…" : "¡ATENCIÓN! El SHA-256 NO coincide.";
                    _isoMetaTxt.Foreground = UiTheme.Br(match ? UiTheme.ColSuccess : UiTheme.ColErr);
                }
                else
                {
                    _isoMetaTxt.Text = "SHA-256: " + sha;
                    _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColSuccess);
                }
            }
            catch (Exception ex)
            {
                _isoMetaTxt.Text = "Error calculando SHA-256: " + ex.Message;
                _isoMetaTxt.Foreground = UiTheme.Br(UiTheme.ColErr);
            }
        }

        private void UpdateStep2Summary()
        {
            List<string> notes = new List<string>();
            bool hardBlock = false;
            if (_diag != null)
            {
                if (_selectedMode == "nousb")
                {
                    if (_diag.FirmwareType != "UEFI")
                    {
                        notes.Add("• El modo sin USB requiere arranque UEFI (tu PC está en BIOS; usa Pendrive USB).");
                        hardBlock = true;
                    }
                    if (_diag.BitLockerState == "Activo")
                    {
                        notes.Add("• BitLocker está activo en C:. Suspéndelo antes de usar el modo sin USB.");
                        hardBlock = true;
                    }
                    if (_diag.SecureBootEnabled == true)
                    {
                        notes.Add("• Secure Boot está activo: el arranque único UEFI fallaría y volvería a Windows. Desactívalo en BIOS/UEFI (Configuración → Recuperación → Inicio avanzado → UEFI) y vuelve a analizar, o usa el modo Pendrive USB.");
                        hardBlock = true;
                    }
                    if (_diag.HasTempPartition)
                    {
                        string lbl = CurrentTempLabel();
                        notes.Add("• Ya existe la partición " + lbl + " (" + _diag.TempDriveLetter + ":). Reinicia para instalar, o vuelve al paso 1 y pulsa «Limpiar " + lbl + "» antes de prepararla de nuevo.");
                        hardBlock = true;
                    }
                    if (_diag.CDriveFreeGb < 12)
                    {
                        notes.Add("• Se requieren al menos 12 GB libres en C: para reducir ~5,5 GB de forma segura.");
                        hardBlock = true;
                    }
                }
                else
                {
                    if (_usbCombo.Items.Count == 0)
                        notes.Add("• No se detectó ningún pendrive USB. Conecta uno de 8 GB o más y pulsa «Actualizar».");
                    UsbDriveInfo selUsb = _usbCombo.SelectedItem as UsbDriveInfo;
                    if (selUsb != null && IsoOps.IsIsoOnUsb(_selectedIsoPath, selUsb))
                    {
                        notes.Add("• La ISO está guardada en el mismo pendrive que vas a borrar. Cópiala primero a tu PC (por ejemplo a Descargas).");
                        hardBlock = true;
                    }
                    if (_diag.SecureBootEnabled == true)
                        notes.Add("• Secure Boot está activo: podrás grabar el pendrive ahora, pero recuerda desactivarlo en BIOS/UEFI antes de arrancar desde el USB (luego puedes reactivarlo con sbctl).");
                }
            }
            if (string.IsNullOrEmpty(_selectedIsoPath) || !File.Exists(_selectedIsoPath))
                notes.Add("• Selecciona o arrastra la imagen oficial anuraos-*.iso.");

            if (notes.Count == 0)
            {
                _step2WarnBox.Visibility = Visibility.Collapsed;
                _step2WarnTxt.Text = "";
            }
            else
            {
                _step2WarnBox.Visibility = Visibility.Visible;
                Color accent = hardBlock ? UiTheme.ColErr : UiTheme.ColWarn;
                _step2WarnBox.Background = UiTheme.Br(hardBlock ? UiTheme.ColErrBg : UiTheme.ColWarnBg);
                _step2WarnIconHost.Content = UiTheme.MakeIcon(UiTheme.IconAlert, accent, 16);
                _step2WarnTxt.Foreground = UiTheme.Br(accent);
                _step2WarnTxt.Text = string.Join("\n", notes.ToArray());
            }

            bool ready = !string.IsNullOrEmpty(_selectedIsoPath) && File.Exists(_selectedIsoPath);
            if (_diag != null && _selectedMode == "nousb")
                ready = ready && _diag.FirmwareType == "UEFI" && _diag.BitLockerState != "Activo" && _diag.SecureBootEnabled != true && _diag.CDriveFreeGb >= 12 && !_diag.HasTempPartition;
            else if (_selectedMode == "usb")
                ready = ready && _usbCombo.SelectedItem != null && !IsoOps.IsIsoOnUsb(_selectedIsoPath, _usbCombo.SelectedItem as UsbDriveInfo);

            _btnStart.IsEnabled = ready && !_busy;
        }

        public void SetProgressState(string title, string sub, double pct, bool active)
        {
            _progTitle.Text = title ?? "";
            _progSub.Text = sub ?? "";
            UpdateProgressBar(pct, active && IsLoaded);
            SetShimmerActive(active);
        }

        public void AppendLogLine(string line)
        {
            _logBox.AppendText(line + "\r\n");
            _logBox.ScrollToEnd();
        }

        private void UpdateProgressBar(double pct, bool animate)
        {
            if (pct < 0) pct = 0;
            if (pct > 100) pct = 100;
            _lastPct = pct;
            _progPctTxt.Text = string.Format("{0:0} %", pct);

            double trackW = _progTrack.ActualWidth > 4 ? _progTrack.ActualWidth : 820;
            double targetW = Math.Round(trackW * pct / 100.0);
            if (animate)
            {
                UiAnim.AnimateWidth(_progFill, targetW, 240);
            }
            else
            {
                _progFill.BeginAnimation(FrameworkElement.WidthProperty, null);
                _progFill.Width = targetW;
            }
        }

        private void SetShimmerActive(bool active)
        {
            if (active)
            {
                _progDot.Fill = UiTheme.Br(UiTheme.ColAccent);
                UiAnim.StartPulse(_progDot, 0.35, 1.0, 0.75);
                if (IsLoaded)
                {
                    _progShimmer.Visibility = Visibility.Visible;
                    TranslateTransform tt = _progShimmer.RenderTransform as TranslateTransform;
                    if (tt == null)
                    {
                        tt = new TranslateTransform(-120, 0);
                        _progShimmer.RenderTransform = tt;
                    }
                    double maxW = _progTrack.ActualWidth > 100 ? _progTrack.ActualWidth + 40 : 860;
                    DoubleAnimation sweep = new DoubleAnimation(-120, maxW, new Duration(TimeSpan.FromSeconds(1.5)))
                    {
                        RepeatBehavior = RepeatBehavior.Forever
                    };
                    tt.BeginAnimation(TranslateTransform.XProperty, sweep);
                }
            }
            else
            {
                UiAnim.StopPulse(_progDot, 1.0);
                _progShimmer.Visibility = Visibility.Collapsed;
                TranslateTransform tt = _progShimmer.RenderTransform as TranslateTransform;
                if (tt != null) tt.BeginAnimation(TranslateTransform.XProperty, null);
            }
        }

        private void CopyLogToClipboard()
        {
            try
            {
                Clipboard.SetText(_logBox.Text ?? "");
                UiTheme.SetButtonContent(_btnCopyLog, "Copiado", UiTheme.IconCheck);
                DispatcherTimer t = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(1600) };
                t.Tick += delegate
                {
                    t.Stop();
                    UiTheme.SetButtonContent(_btnCopyLog, "Copiar registro", UiTheme.IconCopy);
                };
                t.Start();
            }
            catch { }
        }

        private void AppendLog(string line)
        {
            Dispatcher.BeginInvoke(new Action(delegate
            {
                AppendLogLine(line);
            }));
        }

        private async void StartExecution()
        {
            if (_busy) return;
            if (!NativeWin32.IsAdministrator())
            {
                MessageBoxResult r = MessageBox.Show(
                    "Para modificar discos o escribir un USB se necesitan permisos de administrador de Windows.\n\n¿Reiniciar el asistente como administrador ahora?",
                    "Permisos de administrador",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Information);
                if (r == MessageBoxResult.Yes)
                {
                    string args = string.Format("--mode={0} --iso=\"{1}\" --espacio={2}", _selectedMode, _selectedIsoPath, SelectedReserveGb());
                    if (NativeWin32.RelaunchAsAdmin(args))
                        Close();
                }
                return;
            }

            if (_selectedMode == "usb")
            {
                UsbDriveInfo targetUsb = _usbCombo.SelectedItem as UsbDriveInfo;
                if (targetUsb == null) return;
                MessageBoxResult warn = MessageBox.Show(
                    string.Format("Se borrarán TODOS los datos de:\n\n{0}\n\n¿Continuar?", targetUsb.DisplayText),
                    "Confirmar grabación en USB",
                    MessageBoxButton.YesNo,
                    MessageBoxImage.Warning);
                if (warn != MessageBoxResult.Yes) return;
            }
            else
            {
                int reserveGb = SelectedReserveGb();
                bool resuming = ResumeAfterReboot && !_resumeConfirmUsed;
                _resumeConfirmUsed = true;
                if (!resuming)
                {
                    MessageBoxResult warn = MessageBox.Show(
                        (reserveGb > 0
                            ? "Se achicará C: en " + (reserveGb + 6) + " GB:\n\n• " + reserveGb + " GB quedan sin asignar para instalar AnuraOS.\n• ~5,5 GB temporales para el instalador (ANURABOOT).\n\n" +
                              "Windows y tus archivos se conservan, pero cambiar particiones siempre tiene un riesgo: haz antes una copia de seguridad y conecta el cargador si es un portátil. No apagues el PC mientras trabaja.\n\n" +
                              "Si te arrepientes antes de instalar, «Limpiar ANURABOOT» devuelve todo el espacio a C:."
                            : "Se reservarán ~5,5 GB temporales desde C: en una partición FAT32 llamada ANURABOOT.\n\nWindows permanecerá intacto.") +
                        "\n\nEl próximo reinicio entrará al instalador. ¿Continuar?",
                        "Confirmar preparación sin USB",
                        MessageBoxButton.YesNo,
                        reserveGb > 0 ? MessageBoxImage.Warning : MessageBoxImage.Question);
                    if (warn != MessageBoxResult.Yes) return;
                }
            }

            _busy = true;
            _cts = new CancellationTokenSource();
            _logBox.Clear();
            _btnCancel.Visibility = Visibility.Visible;
            _btnCancel.IsEnabled = true;
            _btnDoneBack.Visibility = Visibility.Collapsed;
            _btnRebootNow.Visibility = Visibility.Collapsed;
            UiAnim.AnimateBackground(_progCard, UiTheme.ColSurface, 180);
            SetProgressState("Preparando…", "", 0, true);
            SwitchStep(2);

            try
            {
                if (_selectedMode == "nousb")
                {
                    bool disableFast = _chkFastBoot.IsChecked == true;
                    int reserveGb = SelectedReserveGb();
                    Func<System.Threading.Tasks.Task<string>> prepare = delegate
                    {
                        return IsoOps.PrepareNoUsbBootAsync(
                            _selectedIsoPath,
                            reserveGb * 1024L,
                            disableFast,
                            delegate(string stepTxt) { Dispatcher.BeginInvoke(new Action(delegate { _progTitle.Text = stepTxt; })); },
                            delegate(double pct) { Dispatcher.BeginInvoke(new Action(delegate { UpdateProgressBar(pct, true); })); },
                            AppendLog,
                            _cts.Token);
                    };

                    string guid = null;
                    bool waitingReboot = false;
                    Exception failure = null;
                    try
                    {
                        ShrinkSpaceException sx = null;
                        try { guid = await prepare(); }
                        catch (ShrinkSpaceException e1) { sx = e1; }

                        if (sx != null)
                        {
                            AppendLog(sx.Message);
                            CapSpace(sx.AvailableMb);
                            if (sx.LacksFreeSpace || IsoOps.HasPendingFreeUp)
                                throw new InvalidOperationException(sx.LacksFreeSpace ? sx.Message : FinalShrinkError(sx));
                            if (!AskAutoFreeUp(sx))
                                throw new InvalidOperationException(sx.Message + " Puedes volver a intentarlo y dejar que el asistente lo arregle, o usar el modo «Grabar en pendrive USB».");

                            SetProgressState("Liberando espacio en C:…", "Hibernación, puntos de restauración y memoria virtual.", _lastPct, true);
                            bool needReboot = await IsoOps.FreeUpShrinkSpaceAsync(sx.NeededMb, AppendLog, _cts.Token);
                            if (needReboot)
                            {
                                if (!await IsoOps.ScheduleResumeAfterLogonAsync(_selectedIsoPath, reserveGb, AppendLog))
                                    throw new InvalidOperationException("No se pudo programar que el asistente se abra solo tras reiniciar.");
                                waitingReboot = true;
                                SetProgressState("Hace falta reiniciar", "Al volver a Windows el asistente se abrirá solo y seguirá donde quedó.", 100, false);
                                _progDot.Fill = UiTheme.Br(UiTheme.ColWarn);
                                UiAnim.AnimateBackground(_progCard, UiTheme.ColWarnBg, 200);
                                AppendLog("Reinicio pendiente: el asistente continuará solo al iniciar sesión.");
                                MessageBoxResult rb = MessageBox.Show(
                                    "Para terminar de liberar espacio hay que reiniciar Windows.\n\nAl volver a iniciar sesión, el asistente se abrirá solo y seguirá con la preparación.\n\nGuarda tu trabajo. ¿Reiniciar ahora?",
                                    "Reiniciar para continuar",
                                    MessageBoxButton.YesNo,
                                    MessageBoxImage.Question);
                                if (rb == MessageBoxResult.Yes)
                                {
                                    Process.Start(new ProcessStartInfo { FileName = "shutdown.exe", Arguments = "/r /t 5", UseShellExecute = false, CreateNoWindow = true });
                                    _closeAllowed = true;
                                    Close();
                                }
                            }
                            else
                            {
                                ShrinkSpaceException sx2 = null;
                                try { guid = await prepare(); }
                                catch (ShrinkSpaceException e2) { sx2 = e2; }
                                if (sx2 != null)
                                {
                                    CapSpace(sx2.AvailableMb);
                                    throw new InvalidOperationException(FinalShrinkError(sx2));
                                }
                                _spaceCapGb = int.MaxValue;
                            }
                        }
                    }
                    catch (Exception ex)
                    {
                        failure = ex;
                    }

                    if (!waitingReboot)
                        await IsoOps.RestoreFreedUpSettingsAsync(AppendLog);
                    if (failure != null)
                        System.Runtime.ExceptionServices.ExceptionDispatchInfo.Capture(failure).Throw();
                    if (waitingReboot)
                        return;

                    SetProgressState("¡Instalador de AnuraOS listo!", reserveGb > 0
                        ? "Al reiniciar entrarás a AnuraOS en vivo. En el instalador elige «Instalar junto a Windows»: usará los " + reserveGb + " GB sin asignar."
                        : "Al reiniciar tu PC entrará directo al escritorio en vivo de AnuraOS para instalar.", 100, false);
                    _progDot.Fill = UiTheme.Br(UiTheme.ColSuccess);
                    UiAnim.AnimateBackground(_progCard, UiTheme.ColSuccessBg, 220);
                    UiAnim.EmblemBounce(_logoBox);
                    AppendLog("Completado. GUID de arranque único: " + guid);
                    _btnRebootNow.Visibility = Visibility.Visible;
                }
                else
                {
                    UsbDriveInfo targetUsb = _usbCombo.SelectedItem as UsbDriveInfo;
                    SetProgressState("Validando imagen ISO…", "", 5, true);
                    string err = await IsoOps.ValidateIsoAsync(_selectedIsoPath, AppendLog, _cts.Token);
                    if (!string.IsNullOrEmpty(err)) throw new InvalidOperationException(err);

                    _progTitle.Text = "Escribiendo AnuraOS en " + targetUsb.FriendlyName + "…";
                    await IsoOps.WriteIsoToUsbAsync(
                        _selectedIsoPath,
                        targetUsb,
                        delegate(double pct, string sub)
                        {
                            Dispatcher.BeginInvoke(new Action(delegate
                            {
                                UpdateProgressBar(pct, false);
                                _progSub.Text = sub;
                            }));
                        },
                        AppendLog,
                        _cts.Token);

                    SetProgressState("¡USB listo para arrancar!", "Reinicia tu PC, abre el menú de arranque (F8/F11/F12) y elige el pendrive USB.", 100, false);
                    _progDot.Fill = UiTheme.Br(UiTheme.ColSuccess);
                    UiAnim.AnimateBackground(_progCard, UiTheme.ColSuccessBg, 220);
                    UiAnim.EmblemBounce(_logoBox);
                }
            }
            catch (Exception ex)
            {
                bool cancelled = ex is OperationCanceledException || (_cts != null && _cts.IsCancellationRequested);
                if (cancelled)
                {
                    SetProgressState("Operación cancelada", _selectedMode == "usb"
                        ? "Se detuvo a pedido tuyo. Si ya había empezado a grabar, el pendrive quedó incompleto: vuelve a grabarlo antes de usarlo."
                        : "Se detuvo a pedido tuyo; se deshicieron los cambios.", _lastPct, false);
                    _progDot.Fill = UiTheme.Br(UiTheme.ColWarn);
                    UiAnim.AnimateBackground(_progCard, UiTheme.ColWarnBg, 200);
                    AppendLog("Cancelado por el usuario.");
                }
                else
                {
                    SetProgressState("No se pudo completar", ex.Message, _lastPct, false);
                    _progDot.Fill = UiTheme.Br(UiTheme.ColErr);
                    UiAnim.AnimateBackground(_progCard, UiTheme.ColErrBg, 200);
                    AppendLog("ERROR: " + ex.Message);
                }
            }
            finally
            {
                _busy = false;
                _btnCancel.Visibility = Visibility.Collapsed;
                _btnDoneBack.Visibility = Visibility.Visible;
                RunDiagnosticsAsync();
            }
        }

        private async void RunCleanup()
        {
            if (_busy || _diag == null || !_diag.HasTempPartition) return;
            if (!NativeWin32.IsAdministrator())
            {
                if (NativeWin32.RelaunchAsAdmin(""))
                    Close();
                return;
            }

            string lbl = CurrentTempLabel();
            MessageBoxResult r = MessageBox.Show(
                string.Format("Se eliminará la partición temporal {0}: ({1}), su entrada UEFI, C: recuperará los ~5,5 GB y todo el espacio sin asignar que tenga al lado, y se restaurará Inicio rápido si fue desactivado.\n\nSi ya instalaste AnuraOS, sus particiones no se tocan. Si todavía piensas instalarlo, no limpies aún.\n\n¿Continuar?", _diag.TempDriveLetter, lbl),
                "Limpiar partición temporal",
                MessageBoxButton.YesNo,
                MessageBoxImage.Warning);
            if (r != MessageBoxResult.Yes) return;

            _busy = true;
            _logBox.Clear();
            _btnCancel.Visibility = Visibility.Collapsed;
            _btnRebootNow.Visibility = Visibility.Collapsed;
            _btnDoneBack.Visibility = Visibility.Collapsed;
            UiAnim.AnimateBackground(_progCard, UiTheme.ColSurface, 180);
            SetProgressState("Limpiando partición temporal " + lbl + "…", "Devolviendo espacio a C:…", 50, true);
            SwitchStep(2);

            try
            {
                await IsoOps.CleanNoUsbBootAsync(_diag.TempDriveLetter, AppendLog, CancellationToken.None);
                IsoOps.RemoveResumeTask();
                await IsoOps.RestoreFreedUpSettingsAsync(AppendLog);
                SetProgressState("Limpieza completada", "La partición temporal fue eliminada y el espacio volvió a C:.", 100, false);
                _progDot.Fill = UiTheme.Br(UiTheme.ColSuccess);
                UiAnim.AnimateBackground(_progCard, UiTheme.ColSuccessBg, 220);
                UiAnim.EmblemBounce(_logoBox);
                RunDiagnosticsAsync();
            }
            catch (Exception ex)
            {
                SetProgressState("Error durante la limpieza", ex.Message, _lastPct, false);
                _progDot.Fill = UiTheme.Br(UiTheme.ColErr);
                UiAnim.AnimateBackground(_progCard, UiTheme.ColErrBg, 200);
                AppendLog("ERROR: " + ex.Message);
            }
            finally
            {
                _busy = false;
                _btnDoneBack.Visibility = Visibility.Visible;
            }
        }
    }
}
