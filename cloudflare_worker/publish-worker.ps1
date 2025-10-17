# Publish Cloudflare Worker helper
# Requires: npm i -g wrangler, and `wrangler login` once prior to use.
param(
  [string]$Name = "entreprepare-ai-worker"
)

if (-not (Get-Command wrangler -ErrorAction SilentlyContinue)) {
  Write-Error "wrangler not found. Install with: npm install -g wrangler"
  exit 1
}

# Ensure we are in the cloudflare_worker folder
Push-Location $PSScriptRoot
try {
  Write-Host "Publishing worker '$Name'..."
  wrangler publish ./ai_worker.js --name $Name
  Write-Host "Published. If successful, note the 'workers.dev' URL shown by wrangler above."
} finally {
  Pop-Location
}
