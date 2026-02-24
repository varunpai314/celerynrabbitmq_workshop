# ============================================================
#  test_backend.ps1
#  Full end-to-end test of the DocAnalyser backend.
# ============================================================

$BASE_URL = "https://runtgenological-chidingly-addisyn.ngrok-free.dev"
$HEADERS  = @{ "ngrok-skip-browser-warning" = "true" }

function Write-Color($text, $color) {
    Write-Host $text -ForegroundColor $color
}

# Banner
Write-Host ""
Write-Color "============================================" Cyan
Write-Color "    DocAnalyser Backend -- Live Test        " Cyan
Write-Color "============================================" Cyan
Write-Host ""

# Step 1: Create a dummy document
Write-Color "[1/3] Creating dummy document..." Yellow

$dummyFile = "$env:TEMP\test_document.txt"
Set-Content -Path $dummyFile -Value @"
Workshop Test Document
======================
This is a fake document used to test the DocAnalyser AI pipeline.
It contains multiple paragraphs of text to simulate a real upload.

Section 1: Introduction
The async task queue ensures this document is processed in the background
without blocking the HTTP response.

Section 2: Findings
RabbitMQ holds the task. Celery picks it up. Redis stores the result.
Flutter polls every 2 seconds and shows live progress.

Section 3: Conclusion
Celery + RabbitMQ = Async Done Right.
"@

Write-Color "    Created: $dummyFile" Green
Write-Host ""

# Step 2: Upload the document
Write-Color "[2/3] Uploading document to Django..." Yellow

try {
    $boundary  = [System.Guid]::NewGuid().ToString()
    $fileBytes = [System.IO.File]::ReadAllBytes($dummyFile)
    $fileName  = [System.IO.Path]::GetFileName($dummyFile)
    $userId    = "workshop_tester_$([System.Environment]::UserName)"

    $bodyLines = @(
        "--$boundary",
        "Content-Disposition: form-data; name=`"user_id`"",
        "",
        $userId,
        "--$boundary",
        "Content-Disposition: form-data; name=`"document`"; filename=`"$fileName`"",
        "Content-Type: text/plain",
        "",
        [System.Text.Encoding]::UTF8.GetString($fileBytes),
        "--$boundary--"
    )
    $body = $bodyLines -join "`r`n"

    $uploadHeaders = @{
        "ngrok-skip-browser-warning" = "true"
        "Content-Type" = "multipart/form-data; boundary=$boundary"
    }

    $response = Invoke-RestMethod `
        -Uri "$BASE_URL/upload/" `
        -Method POST `
        -Headers $uploadHeaders `
        -Body ([System.Text.Encoding]::UTF8.GetBytes($body))

    $taskId = $response.task_id
    Write-Color "    Upload successful!" Green
    Write-Color "    Task ID : $taskId" White
    Write-Color "    User ID : $userId" White
    Write-Host ""

} catch {
    Write-Color "    Upload FAILED: $_" Red
    exit 1
}

# Step 3: Poll for status
Write-Color "[3/3] Polling for task status every 2 seconds..." Yellow
Write-Host "      (Watch Flower at localhost:5555/flower to see this task live!)"
Write-Host ""

$lastMessage = ""
$done = $false

while (-not $done) {
    Start-Sleep -Seconds 2

    try {
        $status  = Invoke-RestMethod -Uri "$BASE_URL/status/$taskId/" -Headers $HEADERS
        $state   = $status.state
        $message = $status.message
        $percent = $status.percent

        if ($message -ne $lastMessage) {
            $lastMessage = $message

            switch ($state) {
                "PENDING"  { Write-Color "  PENDING  [ $percent% ] $message" DarkYellow }
                "PROGRESS" { Write-Color "  RUNNING  [ $percent% ] $message" Cyan }
                "SUCCESS"  {
                    Write-Host ""
                    Write-Color "============================================" Green
                    Write-Color "           ANALYSIS COMPLETE!               " Green
                    Write-Color "============================================" Green
                    Write-Color "  Words      : $($status.word_count)"       White
                    Write-Color "  Sentiment  : $($status.sentiment)"        White
                    Write-Color "  Confidence : $($status.confidence)"       White
                    Write-Host ""
                    Write-Color "  Summary:"                                  Yellow
                    Write-Color "  $($status.summary)"                       White
                    Write-Host ""
                    $done = $true
                }
                "FAILURE"  {
                    Write-Host ""
                    Write-Color "============================================" Red
                    Write-Color "   TASK FAILED (expected ~15% of the time)  " Red
                    Write-Color "============================================" Red
                    Write-Color "  Error: $message" Red
                    Write-Host ""
                    Write-Color "  This is intentional! Re-run to try again." DarkYellow
                    Write-Host ""
                    $done = $true
                }
            }
        }

    } catch {
        Write-Color "  Poll error (retrying...): $_" DarkYellow
    }
}

Write-Color "Done! Check Flower for the full task history." Cyan
Write-Host ""