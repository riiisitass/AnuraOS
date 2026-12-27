using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace AnuraInstaller
{
    // Paleta oficial AnuraOS 2 · Tonal Translúcido (shell/theme/Theme.qml y web/estilos.css).
    // Cero bordes decorativos de 1 px; jerarquía por escalones tonales y radios amplios.
    public static class UiTheme
    {
        public static readonly Color ColBg = Color.FromRgb(0x0f, 0x13, 0x1b);
        public static readonly Color ColBgDeep = Color.FromRgb(0x0a, 0x0d, 0x14);
        public static readonly Color ColSurface = Color.FromRgb(0x17, 0x1c, 0x26);
        public static readonly Color ColSurfaceHigh = Color.FromRgb(0x21, 0x28, 0x36);
        public static readonly Color ColSurfaceHover = Color.FromRgb(0x29, 0x32, 0x44);

        public static readonly Color ColTonal = Color.FromRgb(0x1e, 0x32, 0x56);
        public static readonly Color ColTonalHover = Color.FromRgb(0x26, 0x40, 0x6e);
        public static readonly Color ColOnTonal = Color.FromRgb(0xe6, 0xf0, 0xff);

        public static readonly Color ColAccent = Color.FromRgb(0x3b, 0x82, 0xf6);
        public static readonly Color ColAccentFill = Color.FromRgb(0x25, 0x63, 0xeb);
        public static readonly Color ColAccentHover = Color.FromRgb(0x3b, 0x82, 0xf6);
        public static readonly Color ColAccentPress = Color.FromRgb(0x1d, 0x4e, 0xd8);

        public static readonly Color ColFgStrong = Color.FromRgb(0xf2, 0xf4, 0xf8);
        public static readonly Color ColFg = Color.FromRgb(0xd7, 0xdc, 0xe8);
        public static readonly Color ColFgMuted = Color.FromRgb(0x9a, 0xa2, 0xb4);

        public static readonly Color ColSuccess = Color.FromRgb(0x10, 0xb9, 0x81);
        public static readonly Color ColSuccessBg = Color.FromRgb(0x14, 0x28, 0x23);
        public static readonly Color ColWarn = Color.FromRgb(0xf5, 0x9e, 0x0b);
        public static readonly Color ColWarnBg = Color.FromRgb(0x2b, 0x23, 0x15);
        public static readonly Color ColErr = Color.FromRgb(0xef, 0x44, 0x44);
        public static readonly Color ColErrBg = Color.FromRgb(0x2b, 0x18, 0x1c);
        public static readonly Color ColInfo = Color.FromRgb(0x38, 0xbd, 0xf8);

        // Íconos vectoriales Material (viewport 24x24)
        public const string IconRam = "M2,7H4V5H6V7H8V5H10V7H12V5H14V7H16V5H18V7H20V5H22V19H20V17H18V19H16V17H14V19H12V17H10V19H8V17H6V19H4V17H2V7M4,9V15H20V9H4Z";
        public const string IconDisk = "M6,2H18A2,2 0 0,1 20,4V20A2,2 0 0,1 18,22H6A2,2 0 0,1 4,20V4A2,2 0 0,1 6,2M12,4A6,6 0 0,0 6,10C6,13.31 8.69,16 12,16A6,6 0 0,0 18,10A6,6 0 0,0 12,4M12,9A1,1 0 0,1 13,10A1,1 0 0,1 12,11A1,1 0 0,1 11,10A1,1 0 0,1 12,9M7,18V20H10V18H7M12,18V20H17V18H12Z";
        public const string IconChip = "M9,3V5H7A2,2 0 0,0 5,7V9H3V11H5V13H3V15H5V17A2,2 0 0,0 7,19H9V21H11V19H13V21H15V19H17A2,2 0 0,0 19,17V15H21V13H19V11H21V9H19V7A2,2 0 0,0 17,5H15V3H13V5H11V3H9M7,7H17V17H7V7M9,9V15H15V9H9Z";
        public const string IconShield = "M12,2L4,5.5V11.5C4,16.75 7.4,21.55 12,23C16.6,21.55 20,16.75 20,11.5V5.5L12,2M12,4.2L18,6.8V11.5C18,15.65 15.45,19.45 12,20.85C8.55,19.45 6,15.65 6,11.5V6.8L12,4.2Z";
        public const string IconLock = "M12,2A5,5 0 0,0 7,7V10H6A2,2 0 0,0 4,12V20A2,2 0 0,0 6,22H18A2,2 0 0,0 20,20V12A2,2 0 0,0 18,10H17V7A5,5 0 0,0 12,2M12,4A3,3 0 0,1 15,7V10H9V7A3,3 0 0,1 12,4M12,14A2,2 0 0,1 14,16A2,2 0 0,1 12,18A2,2 0 0,1 10,16A2,2 0 0,1 12,14Z";
        public const string IconBolt = "M13,2L4,14H11L10,22L20,10H13L13,2Z";
        public const string IconUsb = "M15,7V11H16V13H13V5H15L12,1L9,5H11V13H8V10.93C8.7,10.56 9.2,9.84 9.2,9A2.2,2.2 0 0,0 7,6.8A2.2,2.2 0 0,0 4.8,9C4.8,9.84 5.3,10.56 6,10.93V13A2,2 0 0,0 8,15H11V18.05C10.3,18.42 9.8,19.15 9.8,20A2.2,2.2 0 0,0 12,22.2A2.2,2.2 0 0,0 14.2,20C14.2,19.15 13.7,18.42 13,18.05V15H16A2,2 0 0,0 18,13V11H19V7H15Z";
        public const string IconIso = "M12,2A10,10 0 0,0 2,12A10,10 0 0,0 12,22A10,10 0 0,0 22,12A10,10 0 0,0 12,2M12,4A8,8 0 0,1 20,12A8,8 0 0,1 12,20A8,8 0 0,1 4,12A8,8 0 0,1 12,4M12,9A3,3 0 0,0 9,12A3,3 0 0,0 12,15A3,3 0 0,0 15,12A3,3 0 0,0 12,9M12,11A1,1 0 0,1 13,12A1,1 0 0,1 12,13A1,1 0 0,1 11,12A1,1 0 0,1 12,11Z";
        public const string IconCheck = "M9,16.17L4.83,12L3.41,13.41L9,19L21,7L19.59,5.59L9,16.17Z";
        public const string IconAlert = "M13,14H11V10H13M13,18H11V16H13M1,21H23L12,2L1,21Z";
        public const string IconRefresh = "M17.65,6.35A7.95,7.95 0 0,0 12,4A8,8 0 0,0 4,12A8,8 0 0,0 12,20C15.73,20 18.84,17.45 19.73,14H17.65C16.83,16.33 14.61,18 12,18A6,6 0 0,1 6,12A6,6 0 0,1 12,6C13.66,6 15.14,6.69 16.22,7.78L13,11H20V4L17.65,6.35Z";
        public const string IconTrash = "M9,3V4H4V6H5V19A2,2 0 0,0 7,21H17A2,2 0 0,0 19,19V6H20V4H15V3H9M7,6H17V19H7V6M9,8V17H11V8H9M13,8V17H15V8H13Z";
        public const string IconCopy = "M19,21H8V7H19M19,5H8A2,2 0 0,0 6,7V21A2,2 0 0,0 8,23H19A2,2 0 0,0 21,21V7A2,2 0 0,0 19,5M16,1H4A2,2 0 0,0 2,3V17H4V3H16V1Z";
        public const string IconPower = "M13,3H11V13H13V3M17.83,5.17L16.41,6.59C18.05,7.91 19,9.9 19,12A7,7 0 0,1 12,19A7,7 0 0,1 5,12C5,9.9 5.95,7.91 7.59,6.59L6.17,5.17C4.23,6.82 3,9.26 3,12A9,9 0 0,0 12,21A9,9 0 0,0 21,12C21,9.26 19.77,6.82 17.83,5.17Z";
        public const string IconFolder = "M10,4H4C2.89,4 2,4.89 2,6V18A2,2 0 0,0 4,20H20A2,2 0 0,0 22,18V8C22,6.89 21.1,6 20,6H12L10,4Z";

        public static Brush Br(Color c)
        {
            SolidColorBrush b = new SolidColorBrush(c);
            b.Freeze();
            return b;
        }

        public static SolidColorBrush MutableBr(Color c)
        {
            return new SolidColorBrush(c);
        }

        public static Color Tint(Color c, byte alpha)
        {
            return Color.FromArgb(alpha, c.R, c.G, c.B);
        }

        public static Brush WindowBgBrush()
        {
            DrawingGroup dg = new DrawingGroup();
            dg.Children.Add(new GeometryDrawing(Br(ColBg), null, new RectangleGeometry(new Rect(0, 0, 1, 1))));

            RadialGradientBrush wash = new RadialGradientBrush();
            wash.Center = new Point(0.84, 0.10);
            wash.GradientOrigin = new Point(0.84, 0.10);
            wash.RadiusX = 0.62;
            wash.RadiusY = 0.56;
            wash.GradientStops.Add(new GradientStop(Color.FromArgb(52, 0x3b, 0x82, 0xf6), 0.0));
            wash.GradientStops.Add(new GradientStop(Color.FromArgb(20, 0x1e, 0x32, 0x56), 0.48));
            wash.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0x0f, 0x13, 0x1b), 1.0));
            wash.Freeze();
            dg.Children.Add(new GeometryDrawing(wash, null, new RectangleGeometry(new Rect(0, 0, 1, 1))));

            DrawingBrush db = new DrawingBrush(dg) { Stretch = Stretch.Fill };
            db.Freeze();
            return db;
        }

        public static Brush AuraGlowBrush()
        {
            RadialGradientBrush b = new RadialGradientBrush();
            b.GradientOrigin = new Point(0.5, 0.5);
            b.Center = new Point(0.5, 0.5);
            b.RadiusX = 0.5;
            b.RadiusY = 0.5;
            b.GradientStops.Add(new GradientStop(Color.FromArgb(115, 0x3b, 0x82, 0xf6), 0.0));
            b.GradientStops.Add(new GradientStop(Color.FromArgb(36, 0x25, 0x63, 0xeb), 0.55));
            b.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0x25, 0x63, 0xeb), 1.0));
            b.Freeze();
            return b;
        }

        public static Brush ProgressFillBrush()
        {
            LinearGradientBrush b = new LinearGradientBrush();
            b.StartPoint = new Point(0, 0.5);
            b.EndPoint = new Point(1, 0.5);
            b.GradientStops.Add(new GradientStop(ColAccentFill, 0.0));
            b.GradientStops.Add(new GradientStop(ColAccent, 1.0));
            b.Freeze();
            return b;
        }

        public static UIElement MakeIcon(string pathData, Color color, double size)
        {
            System.Windows.Shapes.Path p = new System.Windows.Shapes.Path
            {
                Data = Geometry.Parse(pathData),
                Fill = Br(color),
                Stretch = Stretch.Uniform
            };
            Viewbox vb = new Viewbox
            {
                Width = size,
                Height = size,
                Stretch = Stretch.Uniform,
                Child = p,
                VerticalAlignment = VerticalAlignment.Center
            };
            return vb;
        }

        public static Border MakeIconBadge(string pathData, Color accent, double boxSize, double iconSize)
        {
            return new Border
            {
                Width = boxSize,
                Height = boxSize,
                CornerRadius = new CornerRadius(Math.Round(boxSize * 0.32)),
                Background = Br(Tint(accent, 34)),
                BorderThickness = new Thickness(0),
                Child = MakeIcon(pathData, accent, iconSize),
                VerticalAlignment = VerticalAlignment.Center
            };
        }

        public static Button MakeButton(string text, string variant, string iconData)
        {
            Color bgCol = ColSurfaceHigh;
            Color hoverCol = ColSurfaceHover;
            Color pressCol = Color.FromRgb(0x36, 0x3d, 0x4f);
            Color fgCol = ColFgStrong;

            if (variant == "primary")
            {
                bgCol = ColAccentFill;
                hoverCol = ColAccentHover;
                pressCol = ColAccentPress;
                fgCol = Colors.White;
            }
            else if (variant == "tonal")
            {
                bgCol = ColTonal;
                hoverCol = ColTonalHover;
                pressCol = Color.FromRgb(0x18, 0x28, 0x45);
                fgCol = ColOnTonal;
            }
            else if (variant == "warning")
            {
                bgCol = ColWarnBg;
                hoverCol = Color.FromRgb(0x3b, 0x30, 0x1c);
                pressCol = Color.FromRgb(0x24, 0x1d, 0x11);
                fgCol = ColWarn;
            }
            else if (variant == "ghost")
            {
                bgCol = ColSurface;
                hoverCol = ColSurfaceHigh;
                pressCol = ColSurfaceHover;
                fgCol = ColFg;
            }

            string xaml = string.Format(
                "<Style xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' TargetType='Button'>" +
                "<Setter Property='FocusVisualStyle' Value='{{x:Null}}'/>" +
                "<Setter Property='Template'>" +
                "<Setter.Value>" +
                "<ControlTemplate TargetType='Button'>" +
                "<Border x:Name='bd' CornerRadius='19' Background='{{TemplateBinding Background}}' " +
                "BorderBrush='Transparent' BorderThickness='0' Padding='{{TemplateBinding Padding}}'>" +
                "<ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center' RecognizesAccessKey='True'/>" +
                "</Border>" +
                "<ControlTemplate.Triggers>" +
                "<Trigger Property='IsMouseOver' Value='True'>" +
                "<Setter TargetName='bd' Property='Background' Value='{0}'/>" +
                "</Trigger>" +
                "<Trigger Property='IsPressed' Value='True'>" +
                "<Setter TargetName='bd' Property='Background' Value='{1}'/>" +
                "</Trigger>" +
                "<Trigger Property='IsKeyboardFocused' Value='True'>" +
                "<Setter TargetName='bd' Property='BorderBrush' Value='{2}'/>" +
                "<Setter TargetName='bd' Property='BorderThickness' Value='2'/>" +
                "</Trigger>" +
                "<Trigger Property='IsEnabled' Value='False'>" +
                "<Setter Property='Opacity' Value='0.42'/>" +
                "</Trigger>" +
                "</ControlTemplate.Triggers>" +
                "</ControlTemplate>" +
                "</Setter.Value>" +
                "</Setter>" +
                "</Style>",
                ToHex(hoverCol),
                ToHex(pressCol),
                ToHex(ColAccent));

            Button btn = new Button
            {
                MinHeight = 38,
                Padding = new Thickness(18, 8, 18, 8),
                FontSize = 13,
                FontWeight = variant == "primary" ? FontWeights.SemiBold : FontWeights.Medium,
                Foreground = Br(fgCol),
                Background = Br(bgCol),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand,
                Style = (Style)XamlReader.Parse(xaml),
                RenderTransformOrigin = new Point(0.5, 0.5)
            };

            ScaleTransform scale = new ScaleTransform(1.0, 1.0);
            btn.RenderTransform = scale;
            btn.PreviewMouseLeftButtonDown += delegate
            {
                if (!btn.IsEnabled) return;
                AnimateScale(scale, 0.97, 90);
            };
            btn.PreviewMouseLeftButtonUp += delegate { AnimateScale(scale, 1.0, 140); };
            btn.MouseLeave += delegate { AnimateScale(scale, 1.0, 140); };

            btn.Tag = fgCol;
            SetButtonContent(btn, text, iconData);
            return btn;
        }

        public static void SetButtonContent(Button btn, string text, string iconData)
        {
            Color fgCol = (btn.Tag is Color) ? (Color)btn.Tag : ColFgStrong;
            System.Windows.Automation.AutomationProperties.SetName(btn, text);
            if (string.IsNullOrEmpty(iconData))
            {
                btn.Content = text;
                return;
            }
            StackPanel sp = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            UIElement ico = MakeIcon(iconData, fgCol, 15);
            FrameworkElement fe = ico as FrameworkElement;
            if (fe != null) fe.Margin = new Thickness(0, 0, 8, 0);
            sp.Children.Add(ico);
            sp.Children.Add(new TextBlock { Text = text, VerticalAlignment = VerticalAlignment.Center });
            btn.Content = sp;
        }

        public static void ApplyDarkCheckBoxStyle(CheckBox cb)
        {
            const string xaml =
                "<Style xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' TargetType='CheckBox'>" +
                "<Setter Property='FocusVisualStyle' Value='{x:Null}'/>" +
                "<Setter Property='Cursor' Value='Hand'/>" +
                "<Setter Property='Template'>" +
                "<Setter.Value>" +
                "<ControlTemplate TargetType='CheckBox'>" +
                "<Grid Background='Transparent'>" +
                "<Grid.ColumnDefinitions>" +
                "<ColumnDefinition Width='Auto'/>" +
                "<ColumnDefinition Width='*'/>" +
                "</Grid.ColumnDefinitions>" +
                "<Border x:Name='box' Grid.Column='0' Width='20' Height='20' CornerRadius='6' " +
                "Background='#252A35' BorderThickness='0' VerticalAlignment='Center'>" +
                "<Path x:Name='mark' Data='M 4.5 10 L 8.5 14 L 15.5 6' Stroke='#FFFFFF' StrokeThickness='2.2' " +
                "StrokeStartLineCap='Round' StrokeEndLineCap='Round' StrokeLineJoin='Round' Visibility='Collapsed'/>" +
                "</Border>" +
                "<ContentPresenter Grid.Column='1' Margin='10,0,0,0' VerticalAlignment='Center'/>" +
                "</Grid>" +
                "<ControlTemplate.Triggers>" +
                "<Trigger Property='IsMouseOver' Value='True'>" +
                "<Setter TargetName='box' Property='Background' Value='#2E3443'/>" +
                "</Trigger>" +
                "<Trigger Property='IsChecked' Value='True'>" +
                "<Setter TargetName='box' Property='Background' Value='#2563EB'/>" +
                "<Setter TargetName='mark' Property='Visibility' Value='Visible'/>" +
                "</Trigger>" +
                "<Trigger Property='IsKeyboardFocused' Value='True'>" +
                "<Setter TargetName='box' Property='BorderBrush' Value='#3B82F6'/>" +
                "<Setter TargetName='box' Property='BorderThickness' Value='2'/>" +
                "</Trigger>" +
                "</ControlTemplate.Triggers>" +
                "</ControlTemplate>" +
                "</Setter.Value>" +
                "</Setter>" +
                "</Style>";
            cb.Style = (Style)XamlReader.Parse(xaml);
        }

        public static void ApplyDarkSliderStyle(Slider sl)
        {
            const string xaml =
                "<ControlTemplate xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' TargetType='Slider'>" +
                "<Grid Background='Transparent' Height='26'>" +
                "<Border Height='8' CornerRadius='4' Background='#2E3443' VerticalAlignment='Center'/>" +
                "<Track x:Name='PART_Track'>" +
                "<Track.DecreaseRepeatButton><RepeatButton Command='Slider.DecreaseLarge' Focusable='False'><RepeatButton.Template>" +
                "<ControlTemplate TargetType='RepeatButton'><Border Background='Transparent'><Border Height='8' CornerRadius='4' Margin='0,0,-10,0' Background='#2563EB' VerticalAlignment='Center'/></Border></ControlTemplate>" +
                "</RepeatButton.Template></RepeatButton></Track.DecreaseRepeatButton>" +
                "<Track.IncreaseRepeatButton><RepeatButton Command='Slider.IncreaseLarge' Focusable='False'><RepeatButton.Template>" +
                "<ControlTemplate TargetType='RepeatButton'><Border Background='Transparent'/></ControlTemplate>" +
                "</RepeatButton.Template></RepeatButton></Track.IncreaseRepeatButton>" +
                "<Track.Thumb><Thumb Focusable='False' Cursor='Hand'><Thumb.Template>" +
                "<ControlTemplate TargetType='Thumb'><Grid Width='22' Height='22'><Ellipse Fill='#F2F4F8'/><Ellipse Fill='#2563EB' Width='8' Height='8'/></Grid></ControlTemplate>" +
                "</Thumb.Template></Thumb></Track.Thumb>" +
                "</Track>" +
                "<Border x:Name='foco' CornerRadius='8' BorderThickness='2' BorderBrush='#3B82F6' Margin='-5,-3' Visibility='Collapsed' IsHitTestVisible='False'/>" +
                "</Grid>" +
                "<ControlTemplate.Triggers>" +
                "<Trigger Property='IsKeyboardFocused' Value='True'><Setter TargetName='foco' Property='Visibility' Value='Visible'/></Trigger>" +
                "<Trigger Property='IsEnabled' Value='False'><Setter Property='Opacity' Value='0.4'/></Trigger>" +
                "</ControlTemplate.Triggers>" +
                "</ControlTemplate>";
            sl.Template = (ControlTemplate)XamlReader.Parse(xaml);
            sl.FocusVisualStyle = null;
        }

        public static void ApplyDarkComboBoxStyle(ComboBox cb)
        {
            const string itemXaml =
                "<Style xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' TargetType='ComboBoxItem'>" +
                "<Setter Property='Foreground' Value='#F2F4F8'/>" +
                "<Setter Property='Background' Value='Transparent'/>" +
                "<Setter Property='Padding' Value='12,8'/>" +
                "<Setter Property='Cursor' Value='Hand'/>" +
                "<Setter Property='Template'>" +
                "<Setter.Value>" +
                "<ControlTemplate TargetType='ComboBoxItem'>" +
                "<Border x:Name='itemBd' CornerRadius='10' Background='{TemplateBinding Background}' Padding='{TemplateBinding Padding}' Margin='2,1'>" +
                "<ContentPresenter VerticalAlignment='Center'/>" +
                "</Border>" +
                "<ControlTemplate.Triggers>" +
                "<Trigger Property='IsHighlighted' Value='True'>" +
                "<Setter TargetName='itemBd' Property='Background' Value='#293244'/>" +
                "</Trigger>" +
                "<Trigger Property='IsSelected' Value='True'>" +
                "<Setter TargetName='itemBd' Property='Background' Value='#1E3256'/>" +
                "<Setter Property='Foreground' Value='#E6F0FF'/>" +
                "</Trigger>" +
                "</ControlTemplate.Triggers>" +
                "</ControlTemplate>" +
                "</Setter.Value>" +
                "</Setter>" +
                "</Style>";

            const string comboXaml =
                "<Style xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' TargetType='ComboBox'>" +
                "<Setter Property='FocusVisualStyle' Value='{x:Null}'/>" +
                "<Setter Property='Foreground' Value='#F2F4F8'/>" +
                "<Setter Property='Cursor' Value='Hand'/>" +
                "<Setter Property='SnapsToDevicePixels' Value='True'/>" +
                "<Setter Property='Template'>" +
                "<Setter.Value>" +
                "<ControlTemplate TargetType='ComboBox'>" +
                "<Grid>" +
                "<ToggleButton x:Name='ToggleButton' Focusable='False' ClickMode='Press' " +
                "IsChecked='{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}'>" +
                "<ToggleButton.Template>" +
                "<ControlTemplate TargetType='ToggleButton'>" +
                "<Border x:Name='tbBd' CornerRadius='12' Background='#212836' BorderThickness='0' Padding='14,0,12,0'>" +
                "<Grid>" +
                "<Grid.ColumnDefinitions>" +
                "<ColumnDefinition Width='*'/>" +
                "<ColumnDefinition Width='20'/>" +
                "</Grid.ColumnDefinitions>" +
                "<Path Grid.Column='1' HorizontalAlignment='Center' VerticalAlignment='Center' " +
                "Data='M 0 0 L 4.5 5 L 9 0 Z' Fill='#9AA2B4'/>" +
                "</Grid>" +
                "</Border>" +
                "<ControlTemplate.Triggers>" +
                "<Trigger Property='IsMouseOver' Value='True'>" +
                "<Setter TargetName='tbBd' Property='Background' Value='#293244'/>" +
                "</Trigger>" +
                "<Trigger Property='IsChecked' Value='True'>" +
                "<Setter TargetName='tbBd' Property='Background' Value='#293244'/>" +
                "</Trigger>" +
                "</ControlTemplate.Triggers>" +
                "</ControlTemplate>" +
                "</ToggleButton.Template>" +
                "</ToggleButton>" +
                "<ContentPresenter x:Name='ContentSite' IsHitTestVisible='False' " +
                "Content='{TemplateBinding SelectionBoxItem}' " +
                "ContentTemplate='{TemplateBinding SelectionBoxItemTemplate}' " +
                "ContentTemplateSelector='{TemplateBinding ItemTemplateSelector}' " +
                "Margin='14,0,36,0' VerticalAlignment='Center' HorizontalAlignment='Left'/>" +
                "<Popup x:Name='Popup' Placement='Bottom' IsOpen='{TemplateBinding IsDropDownOpen}' " +
                "AllowsTransparency='True' Focusable='False' PopupAnimation='Slide'>" +
                "<Grid x:Name='DropDown' SnapsToDevicePixels='True' " +
                "MinWidth='{TemplateBinding ActualWidth}' MaxHeight='{TemplateBinding MaxDropDownHeight}'>" +
                "<Border x:Name='DropDownBorder' Background='#171C26' BorderThickness='0' CornerRadius='14' Margin='0,6,0,0' Padding='5'>" +
                "<ScrollViewer VerticalScrollBarVisibility='Auto'>" +
                "<StackPanel IsItemsHost='True' KeyboardNavigation.DirectionalNavigation='Contained'/>" +
                "</ScrollViewer>" +
                "</Border>" +
                "</Grid>" +
                "</Popup>" +
                "</Grid>" +
                "</ControlTemplate>" +
                "</Setter.Value>" +
                "</Setter>" +
                "</Style>";

            cb.ItemContainerStyle = (Style)XamlReader.Parse(itemXaml);
            cb.Style = (Style)XamlReader.Parse(comboXaml);
        }

        public static void ApplyDarkScrollBarResources(FrameworkElement root)
        {
            const string sbXaml =
                "<Style xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
                "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml' TargetType='ScrollBar'>" +
                "<Setter Property='Stylus.IsFlicksEnabled' Value='False'/>" +
                "<Setter Property='Width' Value='8'/>" +
                "<Setter Property='MinWidth' Value='8'/>" +
                "<Setter Property='Template'>" +
                "<Setter.Value>" +
                "<ControlTemplate TargetType='ScrollBar'>" +
                "<Grid Background='Transparent' Width='8'>" +
                "<Track x:Name='PART_Track' IsDirectionReversed='True'>" +
                "<Track.DecreaseRepeatButton>" +
                "<RepeatButton Command='ScrollBar.PageUpCommand' Opacity='0' Focusable='False'/>" +
                "</Track.DecreaseRepeatButton>" +
                "<Track.Thumb>" +
                "<Thumb>" +
                "<Thumb.Template>" +
                "<ControlTemplate TargetType='Thumb'>" +
                "<Border x:Name='th' CornerRadius='4' Background='#293244' Margin='1,2'/>" +
                "<ControlTemplate.Triggers>" +
                "<Trigger Property='IsMouseOver' Value='True'>" +
                "<Setter TargetName='th' Property='Background' Value='#1E3256'/>" +
                "</Trigger>" +
                "</ControlTemplate.Triggers>" +
                "</ControlTemplate>" +
                "</Thumb.Template>" +
                "</Thumb>" +
                "</Track.Thumb>" +
                "<Track.IncreaseRepeatButton>" +
                "<RepeatButton Command='ScrollBar.PageDownCommand' Opacity='0' Focusable='False'/>" +
                "</Track.IncreaseRepeatButton>" +
                "</Track>" +
                "</Grid>" +
                "</ControlTemplate>" +
                "</Setter.Value>" +
                "</Setter>" +
                "</Style>";

            Style s = (Style)XamlReader.Parse(sbXaml);
            root.Resources.Add(typeof(ScrollBar), s);
        }

        private static string ToHex(Color c)
        {
            return string.Format("#{0:X2}{1:X2}{2:X2}{3:X2}", c.A, c.R, c.G, c.B);
        }

        private static void AnimateScale(ScaleTransform st, double to, int ms)
        {
            CubicEase ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            Duration d = new Duration(TimeSpan.FromMilliseconds(ms));
            DoubleAnimation ax = new DoubleAnimation(to, d) { EasingFunction = ease };
            DoubleAnimation ay = new DoubleAnimation(to, d) { EasingFunction = ease };
            st.BeginAnimation(ScaleTransform.ScaleXProperty, ax);
            st.BeginAnimation(ScaleTransform.ScaleYProperty, ay);
        }
    }

    public static class UiAnim
    {
        public static void FadeSlideIn(UIElement el, double fromX, double fromY, int durationMs, int delayMs)
        {
            if (el == null) return;
            TranslateTransform tt = el.RenderTransform as TranslateTransform;
            if (tt == null)
            {
                tt = new TranslateTransform();
                el.RenderTransform = tt;
            }

            el.Opacity = 0.0;
            tt.X = fromX;
            tt.Y = fromY;

            CubicEase ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            Duration dur = new Duration(TimeSpan.FromMilliseconds(durationMs));
            TimeSpan delay = TimeSpan.FromMilliseconds(delayMs);

            DoubleAnimation op = new DoubleAnimation(0.0, 1.0, dur)
            {
                BeginTime = delay,
                EasingFunction = ease
            };
            el.BeginAnimation(UIElement.OpacityProperty, op);

            if (Math.Abs(fromX) > 0.1)
            {
                DoubleAnimation ax = new DoubleAnimation(fromX, 0.0, dur)
                {
                    BeginTime = delay,
                    EasingFunction = ease
                };
                tt.BeginAnimation(TranslateTransform.XProperty, ax);
            }
            if (Math.Abs(fromY) > 0.1)
            {
                DoubleAnimation ay = new DoubleAnimation(fromY, 0.0, dur)
                {
                    BeginTime = delay,
                    EasingFunction = ease
                };
                tt.BeginAnimation(TranslateTransform.YProperty, ay);
            }
        }

        public static void EmblemBounce(UIElement el)
        {
            if (el == null) return;
            TranslateTransform tt = el.RenderTransform as TranslateTransform;
            if (tt == null)
            {
                tt = new TranslateTransform();
                el.RenderTransform = tt;
            }

            DoubleAnimation hop = new DoubleAnimation
            {
                From = 0.0,
                To = -5.0,
                Duration = new Duration(TimeSpan.FromMilliseconds(150)),
                AutoReverse = true,
                EasingFunction = new QuadraticEase { EasingMode = EasingMode.EaseOut }
            };
            tt.BeginAnimation(TranslateTransform.YProperty, hop);
        }

        public static void StartPulse(UIElement el, double minOpacity, double maxOpacity, double seconds, int times = 0)
        {
            if (el == null) return;
            DoubleAnimation pulse = new DoubleAnimation
            {
                From = minOpacity,
                To = maxOpacity,
                Duration = new Duration(TimeSpan.FromSeconds(seconds)),
                AutoReverse = true,
                // sin fin solo mientras hay algo en marcha: una animación eterna redibuja la ventana aunque no pase nada
                RepeatBehavior = times > 0 ? new RepeatBehavior(times) : RepeatBehavior.Forever,
                EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut }
            };
            el.BeginAnimation(UIElement.OpacityProperty, pulse);
        }

        public static void StopPulse(UIElement el, double settledOpacity)
        {
            if (el == null) return;
            el.BeginAnimation(UIElement.OpacityProperty, null);
            el.Opacity = settledOpacity;
        }

        public static void AnimateBackground(Border b, Color target, int ms)
        {
            if (b == null) return;
            SolidColorBrush sb = b.Background as SolidColorBrush;
            if (sb == null || sb.IsFrozen)
            {
                sb = UiTheme.MutableBr(sb != null ? sb.Color : target);
                b.Background = sb;
            }
            ColorAnimation ca = new ColorAnimation(target, new Duration(TimeSpan.FromMilliseconds(ms)))
            {
                EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut }
            };
            sb.BeginAnimation(SolidColorBrush.ColorProperty, ca);
        }

        public static void AnimateWidth(FrameworkElement el, double toWidth, int ms)
        {
            if (el == null) return;
            double from = double.IsNaN(el.Width) ? el.ActualWidth : el.Width;
            if (double.IsNaN(from) || from < 0) from = 0;
            DoubleAnimation da = new DoubleAnimation(from, Math.Max(0, toWidth), new Duration(TimeSpan.FromMilliseconds(ms)))
            {
                EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut }
            };
            el.BeginAnimation(FrameworkElement.WidthProperty, da);
        }
    }
}
