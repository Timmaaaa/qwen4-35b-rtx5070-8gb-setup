param(
    [string]$BaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ApiKey = "local-no-key-needed"
)

$env:OPENAI_BASE_URL =$BaseUrl
$env:OPENAI_API_KEY =$ApiKey

Write-Host "Connecting Qwen Code CLI to $BaseUrl ..." -ForegroundColor Cyan
qwen