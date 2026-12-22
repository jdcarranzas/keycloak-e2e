# PSScriptAnalyzer over the scripts given as arguments (KC-05); exceptions and their reasons in PSScriptAnalyzerSettings.psd1.
$found = $args | ForEach-Object { Invoke-ScriptAnalyzer -Path $_ -Settings ./PSScriptAnalyzerSettings.psd1 }
$found | ForEach-Object { '{0}:{1} {2} {3}' -f $_.ScriptPath, $_.Line, $_.RuleName, $_.Message }
'PSScriptAnalyzer: {0} files, {1} findings' -f $args.Count, @($found).Count
if ($found) { exit 1 }
