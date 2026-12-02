# Full-screen neon backdrop so the glass screenshots have something pretty to blur (and no desktop shows).
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp = New-Object System.Drawing.Bitmap $scr.Width, $scr.Height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.Rectangle 0, 0, $scr.Width, $scr.Height), ([System.Drawing.Color]::FromArgb(255, 14, 6, 36)), ([System.Drawing.Color]::FromArgb(255, 4, 18, 40)), 35.0
$g.FillRectangle($bg, 0, 0, $scr.Width, $scr.Height)
function Blob($cx, $cy, $r, $col) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddEllipse([single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
    $pb = New-Object System.Drawing.Drawing2D.PathGradientBrush $path
    $pb.CenterColor = $col
    $pb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, $col.R, $col.G, $col.B))
    $g.FillPath($pb, $path)
}
$W = $scr.Width; $H = $scr.Height
Blob ($W * 0.22) ($H * 0.30) ($H * 0.55) ([System.Drawing.Color]::FromArgb(230, 255, 43, 214))
Blob ($W * 0.80) ($H * 0.25) ($H * 0.50) ([System.Drawing.Color]::FromArgb(220, 0, 229, 255))
Blob ($W * 0.55) ($H * 0.85) ($H * 0.55) ([System.Drawing.Color]::FromArgb(220, 140, 70, 255))
Blob ($W * 0.05) ($H * 0.95) ($H * 0.35) ([System.Drawing.Color]::FromArgb(200, 255, 140, 60))
Blob ($W * 0.97) ($H * 0.80) ($H * 0.30) ([System.Drawing.Color]::FromArgb(200, 40, 255, 160))
# thin synthwave grid
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(40, 255, 255, 255)), 1
for ($x = 0; $x -lt $W; $x += 64) { $g.DrawLine($pen, $x, 0, $x, $H) }
for ($y = 0; $y -lt $H; $y += 64) { $g.DrawLine($pen, 0, $y, $W, $y) }

$f = New-Object System.Windows.Forms.Form
$f.FormBorderStyle = 'None'; $f.StartPosition = 'Manual'; $f.Bounds = $scr; $f.TopMost = $true
$f.BackgroundImage = $bmp; $f.ShowInTaskbar = $false; $f.Text = 'gf-backdrop'
[System.Windows.Forms.Application]::Run($f)
