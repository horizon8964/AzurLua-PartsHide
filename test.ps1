param([Parameter(Mandatory=$true)][string]$LoaderRoot)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
foreach($fixture in @('core','editor','names','profiles')) {
 python tests/run.py $LoaderRoot $fixture
 if($LASTEXITCODE -ne 0){throw ('Fixture failed: '+$fixture)}
}
