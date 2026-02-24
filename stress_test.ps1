# ============================================================
#  stress_test.ps1
#  Fires N parallel document uploads simultaneously and tracks
#  all of them concurrently -- simulates your workshop audience.
# ============================================================

param(
    [int]$Users = 10   # change this to simulate more users: .\stress_test.ps1 -Users 20
)

$BASE_URL = "https://runtgenological-chidingly-addisyn.ngrok-free.dev"
$HEADERS  = @{ "ngrok-skip-browser-warning" = "true" }

function Write-Color($text, $color) {
    Write-Host $text -ForegroundColor $color
}

Write-Host ""
Write-Color "============================================" Cyan
Write-Color "   DocAnalyser -- Stress Test               " Cyan
Write-Color "   Simulating $Users concurrent users        " Cyan
Write-Color "============================================" Cyan
Write-Host ""

# ── Build a multipart body ────────────────────────────────────
function New-MultipartBody($boundary, $userId, $content) {
    $bodyLines = @(
        "--$boundary",
        "Content-Disposition: form-data; name=`"user_id`"",
        "",
        $userId,
        "--$boundary",
        "Content-Disposition: form-data; name=`"document`"; filename=`"test_$userId.txt`"",
        "Content-Type: text/plain",
        "",
        $content,
        "--$boundary--"
    )
    return $bodyLines -join "`r`n"
}

$fileContent = @"
Workshop Stress Test Document
==============================
This document is part of a concurrent load test.
It simulates multiple audience members uploading simultaneously.
The async pipeline should handle all of these without breaking a sweat.
Section 1: Async is essential when tasks are CPU or IO heavy.
Section 2: RabbitMQ queues all tasks safely.
Section 3: Celery workers process them in parallel.
Conclusion: This is why we are here.
"@

# ── Step 1: Fire all uploads simultaneously ───────────────────
Write-Color "[1/2] Firing $Users uploads simultaneously..." Yellow
Write-Host ""

$taskIds = @{}
$uploadJobs = @()

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

for ($i = 1; $i -le $Users; $i++) {
    $userId = "stress_user_$i"

    $uploadJobs += Start-Job -ScriptBlock {
        param($baseUrl, $userId, $content, $headers)

        try {
            $boundary = [System.Guid]::NewGuid().ToString()
            $bodyLines = @(
                "--$boundary",
                "Content-Disposition: form-data; name=`"user_id`"",
                "",
                $userId,
                "--$boundary",
                "Content-Disposition: form-data; name=`"document`"; filename=`"test_$userId.txt`"",
                "Content-Type: text/plain",
                "",
                $content,
                "--$boundary--"
            )
            $body = $bodyLines -join "`r`n"

            $uploadHeaders = @{
                "ngrok-skip-browser-warning" = "true"
                "Content-Type" = "multipart/form-data; boundary=$boundary"
            }

            $response = Invoke-RestMethod `
                -Uri "$baseUrl/upload/" `
                -Method POST `
                -Headers $uploadHeaders `
                -Body ([System.Text.Encoding]::UTF8.GetBytes($body))

            return @{ userId = $userId; taskId = $response.task_id; success = $true }
        } catch {
            return @{ userId = $userId; taskId = $null; success = $false; error = $_.ToString() }
        }

    } -ArgumentList $BASE_URL, $userId, $fileContent, $HEADERS
}

# Wait for all uploads to finish
$results = $uploadJobs | Wait-Job | Receive-Job
$uploadJobs | Remove-Job

$stopwatch.Stop()
Write-Color "    All $Users uploads fired in $($stopwatch.ElapsedMilliseconds)ms" Green
Write-Host ""

# Collect task IDs
$successCount = 0
foreach ($result in $results) {
    if ($result.success) {
        $taskIds[$result.userId] = $result.taskId
        $successCount++
        Write-Color "    $($result.userId) --> Task $($result.taskId.Substring(0,8))..." White
    } else {
        Write-Color "    $($result.userId) --> UPLOAD FAILED: $($result.error)" Red
    }
}

Write-Host ""
Write-Color "    $successCount / $Users uploads successful" $(if ($successCount -eq $Users) { "Green" } else { "Yellow" })
Write-Host ""

if ($successCount -eq 0) {
    Write-Color "No tasks to poll. Exiting." Red
    exit 1
}

# ── Step 2: Poll all tasks until every one is done ────────────
Write-Color "[2/2] Polling all $successCount tasks until complete..." Yellow
Write-Host "      (Watch Flower at localhost:5555/flower -- you should see $successCount tasks!)"
Write-Host ""

$completed  = @{}
$failed     = @{}
$totalDone  = 0
$pollStart  = Get-Date

while ($totalDone -lt $successCount) {
    Start-Sleep -Seconds 2

    foreach ($userId in $taskIds.Keys) {
        if ($completed.ContainsKey($userId) -or $failed.ContainsKey($userId)) {
            continue
        }

        try {
            $status = Invoke-RestMethod `
                -Uri "$BASE_URL/status/$($taskIds[$userId])/" `
                -Headers $HEADERS

            $state = $status.state

            if ($state -eq "SUCCESS") {
                $elapsed = [int]((Get-Date) - $pollStart).TotalSeconds
                $completed[$userId] = $status
                $totalDone++
                Write-Color "  [${elapsed}s] $userId --> DONE ($($status.sentiment), $($status.confidence))" Green
            }
            elseif ($state -eq "FAILURE") {
                $elapsed = [int]((Get-Date) - $pollStart).TotalSeconds
                $failed[$userId] = $status
                $totalDone++
                Write-Color "  [${elapsed}s] $userId --> FAILED (expected ~15%)" Red
            }
        } catch {
            # transient error, skip this poll cycle
        }
    }
}

# ── Summary ───────────────────────────────────────────────────
$totalElapsed = [int]((Get-Date) - $pollStart).TotalSeconds

Write-Host ""
Write-Color "============================================" Cyan
Write-Color "              STRESS TEST SUMMARY           " Cyan
Write-Color "============================================" Cyan
Write-Color "  Total users    : $Users"                   White
Write-Color "  Successful     : $($completed.Count)"      Green
Write-Color "  Failed (~15%)  : $($failed.Count)"         $(if ($failed.Count -gt 0) { "Red" } else { "Green" })
Write-Color "  Total time     : ${totalElapsed}s"         White
Write-Color "  Avg per task   : $([math]::Round($totalElapsed / $successCount, 1))s" White
Write-Host ""
Write-Color "  Check Flower for the full task history!" Cyan
Write-Host ""