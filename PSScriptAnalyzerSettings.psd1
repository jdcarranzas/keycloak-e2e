# PSScriptAnalyzer settings for `just lint` (KC-05). Every excluded rule carries its reason.
@{
    ExcludeRules = @(
        # Interactive operator scripts (deploy, GameDay, test runners): coloured console output is their interface,
        # it is not meant to be captured from the pipeline.
        'PSAvoidUsingWriteHost',
        # Calls to small helpers defined in the same script (Add-Verdict, Write-Check) read better positionally.
        'PSAvoidUsingPositionalParameters',
        # PowerShell 7 reads UTF-8 without BOM; a BOM would break the files under bash and git diff.
        'PSUseBOMForUnicodeEncodedFile'
    )
}
