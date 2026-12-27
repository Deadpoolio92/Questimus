# Registers the "Questimus Data Backup" scheduled task (run elevated once).
# Daily at 16:00; no logon trigger.
$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"C:\Users\Karol\Projects\Questimus\scripts\backup-data.ps1`""
$t1 = New-ScheduledTaskTrigger -Daily -At 4:00pm
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName "Questimus Data Backup" -Action $action -Trigger $t1 -Settings $settings -Description "Daily backup of Questimus (Plane) data to the private questimus-data-backup repo" -Force
