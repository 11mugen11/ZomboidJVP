# Builds the Steam Workshop upload folder for Justyn's Adventure Pack (mod ID JustynsVehiclePack).
#
# Source of truth: <repo>\JustynsVehiclePack (keep editing there; it stays fully commented).
# Output:          %USERPROFILE%\Desktop\JustynsVehiclePack Workshop   (the only copy kept)
#                    workshop.txt, preview.png, Contents\mods\JustynsVehiclePack\...
#
# What the build does every time:
#   1. Copies the mod, leaving out developer notes/changelogs, PACKAGE_MANIFEST.json and credits\.
#   2. Strips code comments (Lua --, script /* */, XML <!-- -->, ASCII FBX ; notes) so no
#      development notes ship. Line numbers are preserved so error logs still match the repo.
#   3. Adds CREDITS.txt, workshop.txt and preview.png from <repo>\workshop.
#   4. Keeps the Workshop item id that the game writes into workshop.txt after the first
#      upload, so later uploads update the same item instead of creating a new one.
#   5. Scans the result for AI / other-mod references and fails if any are found.
#
# Usage (from any folder):
#   build:   powershell -ExecutionPolicy Bypass -File "<repo>\tools\build_workshop.ps1"
#   upload:  ... build_workshop.ps1 -Stage     (temporary copy into %USERPROFILE%\Zomboid\Workshop,
#                                              the only place the game uploads from)
#            Project Zomboid: Main menu > Workshop > Create and update items > JustynsVehiclePack
#            ... build_workshop.ps1 -Unstage   (copies the Workshop id back to the Desktop folder
#                                              and deletes the temporary copy)

param(
    [string]$Repo = (Split-Path -Parent $PSScriptRoot),
    [string]$Dest = (Join-Path ([Environment]::GetFolderPath("Desktop")) "JustynsVehiclePack Workshop"),
    [switch]$Stage,
    [switch]$Unstage
)
$ErrorActionPreference = "Stop"
$modName = "JustynsVehiclePack"
$staged = Join-Path $env:USERPROFILE "Zomboid\Workshop\$modName"

if ($Stage) {
    if (-not (Test-Path (Join-Path $Dest "Contents\mods\$modName\42\mod.info"))) { throw "Build first: nothing at $Dest" }
    if (Test-Path $staged) { Remove-Item -Recurse -Force $staged }
    Copy-Item -Recurse $Dest $staged
    "Staged for upload: $staged"
    "Upload it in Project Zomboid (Workshop > Create and update items > $modName), then run with -Unstage."
    exit 0
}
if ($Unstage) {
    if (-not (Test-Path $staged)) { "Nothing staged at $staged"; exit 0 }
    $m = Select-String -Path (Join-Path $staged "workshop.txt") -Pattern '^id=(\d+)' | Select-Object -First 1
    if ($m) {
        Copy-Item (Join-Path $staged "workshop.txt") (Join-Path $Dest "workshop.txt") -Force
        "Workshop id $($m.Matches[0].Groups[1].Value) saved to $Dest\workshop.txt"
    } else { "No Workshop id found in the staged workshop.txt (was the upload completed?)" }
    Remove-Item -Recurse -Force $staged
    "Removed temporary copy $staged"
    exit 0
}
$src = Join-Path $Repo $modName
$meta = Join-Path $Repo "workshop"
if (-not (Test-Path (Join-Path $src "42\mod.info"))) { throw "Mod source not found at $src" }

Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
public static class WorkshopClean
{
    static readonly Encoding Utf8 = new UTF8Encoding(false);
    static string ReadText(string p, out bool bom)
    {
        var b = File.ReadAllBytes(p);
        bom = b.Length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF;
        return bom ? Utf8.GetString(b, 3, b.Length - 3) : Utf8.GetString(b);
    }
    static void WriteText(string p, string s, bool bom) { File.WriteAllText(p, s, new UTF8Encoding(bom)); }
    static string Newlines(string s) { var sb = new StringBuilder(); foreach (var c in s) if (c == '\n') sb.Append('\n'); return sb.ToString(); }
    static string TrimLines(string s) { return Regex.Replace(s, @"[ \t]+(\r?\n)", "$1"); }

    // Lua: removes -- and --[[ ]] comments, never touching strings or long strings.
    public static string StripLua(string s)
    {
        var o = new StringBuilder(s.Length); int i = 0;
        while (i < s.Length)
        {
            char c = s[i];
            if (c == '"' || c == '\'')
            {
                int st = i; i++;
                while (i < s.Length && s[i] != c && s[i] != '\n') { if (s[i] == '\\') i++; i++; }
                i = Math.Min(s.Length, i + 1); o.Append(s, st, i - st); continue;
            }
            if (c == '[' && i + 1 < s.Length && (s[i + 1] == '[' || s[i + 1] == '='))
            {
                int j = i + 1, lvl = 0; while (j < s.Length && s[j] == '=') { lvl++; j++; }
                if (j < s.Length && s[j] == '[')
                {
                    string close = "]" + new string('=', lvl) + "]"; int e = s.IndexOf(close, j);
                    e = e < 0 ? s.Length : e + close.Length; o.Append(s, i, e - i); i = e; continue;
                }
            }
            if (c == '-' && i + 1 < s.Length && s[i + 1] == '-')
            {
                int j = i + 2;
                if (j < s.Length && s[j] == '[')
                {
                    int k = j + 1, lvl = 0; while (k < s.Length && s[k] == '=') { lvl++; k++; }
                    if (k < s.Length && s[k] == '[')
                    {
                        string close = "]" + new string('=', lvl) + "]"; int e = s.IndexOf(close, k);
                        e = e < 0 ? s.Length : e + close.Length; o.Append(Newlines(s.Substring(i, e - i))); i = e; continue;
                    }
                }
                while (i < s.Length && s[i] != '\n') i++;
                continue;
            }
            o.Append(c); i++;
        }
        return TrimLines(o.ToString());
    }
    // Scripts / sandbox options: /* */ block comments (as the game's script parser treats them).
    public static string StripBlock(string s)
    {
        var o = new StringBuilder(s.Length); int i = 0;
        while (i < s.Length)
        {
            if (s[i] == '/' && i + 1 < s.Length && s[i + 1] == '*')
            {
                int e = s.IndexOf("*/", i + 2); e = e < 0 ? s.Length : e + 2;
                o.Append(Newlines(s.Substring(i, e - i))); i = e; continue;
            }
            o.Append(s[i]); i++;
        }
        return TrimLines(o.ToString());
    }
    public static string StripXml(string s) { return Regex.Replace(s, @"<!--.*?-->", m => Newlines(m.Value), RegexOptions.Singleline); }
    // ASCII FBX: keep the required "; FBX x.y.z project file" header, drop other ; note lines.
    public static string StripFbx(string s)
    {
        var lines = s.Split('\n'); var o = new StringBuilder();
        for (int k = 0; k < lines.Length; k++)
        {
            var l = lines[k];
            if (k > 0 && l.StartsWith("; ")) continue;
            o.Append(l); if (k < lines.Length - 1) o.Append('\n');
        }
        return o.ToString();
    }
    public static int CleanFile(string path)
    {
        string ext = Path.GetExtension(path).ToLowerInvariant();
        if (ext == ".fbx")
        {
            var head = new byte[18]; using (var f = File.OpenRead(path)) f.Read(head, 0, 18);
            if (Encoding.ASCII.GetString(head) == "Kaydara FBX Binary") return 0;
            var raw = File.ReadAllText(path, Encoding.GetEncoding(28591));
            var n = StripFbx(raw); if (n == raw) return 0;
            File.WriteAllText(path, n, Encoding.GetEncoding(28591)); return 1;
        }
        bool bom; string s;
        if (ext == ".lua") { s = ReadText(path, out bom); var n = StripLua(s); if (n == s) return 0; WriteText(path, n, bom); return 1; }
        if (ext == ".txt") { s = ReadText(path, out bom); var n = StripBlock(s); if (n == s) return 0; WriteText(path, n, bom); return 1; }
        if (ext == ".xml") { s = ReadText(path, out bom); var n = StripXml(s); if (n == s) return 0; WriteText(path, n, bom); return 1; }
        return 0;
    }
}
'@

# --- 1. fresh output, keeping the Workshop id ---------------------------------------
$workshopTxt = Join-Path $Dest "workshop.txt"
$existingId = $null
if (Test-Path $workshopTxt) {
    $m = Select-String -Path $workshopTxt -Pattern '^id=(\d+)' | Select-Object -First 1
    if ($m) { $existingId = $m.Matches[0].Groups[1].Value }
}
New-Item -ItemType Directory -Force $Dest | Out-Null
$contents = Join-Path $Dest "Contents\mods\$modName"
if (Test-Path (Join-Path $Dest "Contents")) { Remove-Item -Recurse -Force (Join-Path $Dest "Contents") }
New-Item -ItemType Directory -Force $contents | Out-Null

# --- 2. copy the mod, leaving out developer material ---------------------------------
$excludeTop = @("PACKAGE_MANIFEST.json", "INSTALL_AND_USE.txt", "MOBILE_GENERATOR.txt", "CREDITS.txt")
$copied = 0
Get-ChildItem -Path $src -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($src.Length + 1)
    $parts = $rel -split '\\'
    if ($parts[0] -eq "credits") { return }
    if ($parts.Count -eq 1 -and $excludeTop -contains $parts[0]) { return }
    # changelog/notes .txt files directly in 42\ (everything under 42\media is kept)
    if ($parts.Count -eq 2 -and $parts[0] -eq "42" -and $_.Extension -eq ".txt") { return }
    $target = Join-Path $contents $rel
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    Copy-Item $_.FullName $target
    $copied++
}

# --- 3. strip comments -------------------------------------------------------------------
$cleaned = 0
Get-ChildItem -Path $contents -Recurse -File -Include *.lua, *.txt, *.xml, *.fbx | ForEach-Object {
    $cleaned += [WorkshopClean]::CleanFile($_.FullName)
}

# --- 4. credits, workshop metadata, preview -----------------------------------------------
Copy-Item (Join-Path $meta "CREDITS.txt") (Join-Path $contents "CREDITS.txt")
Copy-Item (Join-Path $meta "preview.png") (Join-Path $Dest "preview.png") -Force
$lines = Get-Content (Join-Path $meta "workshop.txt")
# The id recorded in the repo template wins; otherwise keep the one from the last build.
$templateId = ($lines | Where-Object { $_ -match '^id=(\d+)$' } | Select-Object -First 1)
if ($templateId) { $existingId = $templateId.Substring(3) }
elseif ($existingId) {
    $out = @(); foreach ($l in $lines) { $out += $l; if ($l -like "version=*") { $out += "id=$existingId" } }
    $lines = $out
}
[IO.File]::WriteAllLines($workshopTxt, $lines, (New-Object Text.UTF8Encoding($false)))

# --- 5. scan for references that must not ship ---------------------------------------------
$terms = @(
    @{ re = '(?i)\b(claude|anthropic|chatgpt|openai|codex|copilot|gemini)\b'; what = "AI tool" },
    @{ re = '\bAI\b'; what = "AI" },
    @{ re = '(?i)(emre|\bre9\b|re9[a-z_])'; what = "RE9 / Emre" },
    @{ re = '(?i)(zombiebuddy|viewpoint|autotsar|tsarslib|tsar''s|ibrrus|rentcollector|nightfang|sketchfab|osmosikum)'; what = "other mod / author" },
    @{ re = '\bMiG\b|\bJay\b'; what = "dev note" },
    @{ re = '(?i)(workshop\s*(id|request)|github|supplied by the user)'; what = "dev note" }
)
# Functional compatibility code that has to name another mod's Lua global to detect it.
# (Cessna: skip the 2D overlay draw while a 3D camera mod is drawing the world.)
$allow = @('local vp = Viewpoint')
$hits = @()
Get-ChildItem -Path $contents -Recurse -File -Include *.lua, *.txt, *.xml, *.json, *.info | Where-Object { $_.Name -ne "CREDITS.txt" } | ForEach-Object {
    $file = $_.FullName.Substring($contents.Length + 1)
    $n = 0
    foreach ($line in [IO.File]::ReadAllLines($_.FullName)) {
        $n++
        if ($allow -contains $line.Trim()) { continue }
        foreach ($t in $terms) { if ($line -match $t.re) { $hits += ("{0}:{1} [{2}] {3}" -f $file, $n, $t.what, $line.Trim()) } }
    }
}

$size = (Get-ChildItem -Path $Dest -Recurse -File | Measure-Object -Property Length -Sum).Sum
"Built $Dest"
"  files copied: $copied   comment-stripped: $cleaned   total size: {0:N1} MB" -f ($size / 1MB)
if ($existingId) { "  workshop id kept: $existingId" } else { "  no workshop id yet (first upload will create the item)" }
if ($hits.Count -gt 0) {
    "  REFERENCE CHECK FAILED - $($hits.Count) line(s) must be cleaned in the repo source:"
    $hits | Select-Object -First 80 | ForEach-Object { "    $_" }
    exit 1
}
"  reference check passed"
