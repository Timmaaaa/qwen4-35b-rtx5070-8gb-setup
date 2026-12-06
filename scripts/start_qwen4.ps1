param(
    [ValidateSet("Max64K", "Max128K", "Headroom64K")]
    [string]$Profile = "Max64K",
    [string]$LlamaServer = "D:\AI\llama.cpp\llama-server.exe",
    [string]$ModelPath = "D:\AI\models\Qwen4-35B-A3B-GGUF\UD-Q4_K_M\Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf",
    [string]$BindHost = "127.0.0.1",
    [int]$Port = 8080
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $LlamaServer)) {
    Write-Error "llama-server.exe not found at: $LlamaServer"
    exit 1
}
if (-not (Test-Path $ModelPath)) {
    Write-Error "Model GGUF not found at: $ModelPath"
    exit 1
}

$Profiles = @{
    "Max64K" = @{
        Ctx   = 65536
        Ncmoe = 36
        Ctk   = "q8_0"
        Ctv   = "q4_0"
        Ub    = 256
        Desc  = "64K Context (~52.5 t/s | ~7.22 GB VRAM)"
    }
    "Max128K" = @{
        Ctx   = 131072
        Ncmoe = 37
        Ctk   = "q8_0"
        Ctv   = "q4_0"
        Ub    = 256
        Desc  = "128K Ultra-Context (~50.5 t/s | ~7.39 GB VRAM)"
    }
    "Headroom64K" = @{
        Ctx   = 65536
        Ncmoe = 38
        Ctk   = "q8_0"
        Ctv   = "q4_0"
        Ub    = 512
        Desc  = "64K Safe Headroom (~49.5 t/s | ~6.25 GB VRAM)"
    }
}

$Cfg = $Profiles[$Profile]
Write-Host "Starting Qwen4-35B-A3B [$Profile] on http://${BindHost}:${Port} -> $($Cfg.Desc)" -ForegroundColor Cyan

$ArgsList = @(
    "-m", $ModelPath,
    "--host", $BindHost,
    "--port", $Port,
    "-c", $Cfg.Ctx,
    "-ngl", "99",
    "-ncmoe", $Cfg.Ncmoe,
    "-ot", "per_layer_token_embd=CPU",
    "--load-mode", "mmap",
    "--lazy-mode", "on",
    "-fa", "on",
    "-ctk", $Cfg.Ctk,
    "-ctv", $Cfg.Ctv,
    "-b", "2048",
    "-ub", $Cfg.Ub,
    "-t", "16",
    "-tb", "20",
    "--poll", "0",
    "--spec-type", "draft-mtp",
    "--spec-draft-n-max", "2",
    "--jinja",
    "--temp", "0.7",
    "--top-p", "0.9",
    "--top-k", "20",
    "--min-p", "0.0"
)

& $LlamaServer @ArgsList