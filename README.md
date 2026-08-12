# Azure Monitoring & Alerting

A Bicep-deployed Azure Monitor Log Search Alert that watches Storage Account blob-read logs and fires when repeated non-2xx (redirect, client-error, or server-error) responses occur within a 5-minute window, notifying via email through an Action Group.

## Architecture

| Resource | Role |
|---|---|
| Storage Account (`storagelogsloganalytics`) | Monitored resource; source of blob request logs |
| Log Analytics Workspace (`log-analytics-workspace`, PerGB2018) | Central log store, queried by the alert rule via KQL |
| Diagnostic Setting | Forwards blob service `StorageRead` logs to the Workspace |
| Scheduled Query Rule (`alert-storage-error-rate`) | Runs every 5 minutes; fires on 5+ distinct non-2xx status/operation combinations (see Traps & Fixes) |
| Action Group (`ag-monitoring-alerts`) | Sends an email notification when the alert fires |

```
Storage Account → Diagnostic Setting → Log Analytics Workspace → Scheduled Query Rule → Action Group → Email
```

## Deployment

```bash
az deployment group create \
  --resource-group <rg-name> \
  --template-file main.bicep \
  --parameters alertEmail=<your-email>
```

## Traps & Fixes

### Trap: Alert Scope Set as a Literal String
**Problem:** The alert rule's `scopes` property wasn't recognized — Azure couldn't resolve it to the Log Analytics Workspace.
**Cause:** The value was written as a quoted string (`'logAnalyticsWorkspace.id'`), which Bicep treats as literal text, not a reference to the workspace resource.
**Fix:**
```bicep
// Before
scopes: [
  'logAnalyticsWorkspace.id'
]

// After
scopes: [
  logAnalyticsWorkspace.id
]
```

### Trap: Email Address Set as a Literal String
**Problem:** The Action Group's `emailAddress` held the literal text `"alertEmail"` instead of an actual address.
**Cause:** Same root cause as the scope trap above — the value was quoted (`'alertEmail'`), so Bicep read it as literal text instead of a reference to the `alertEmail` parameter.
**Fix:**
```bicep
// Before
emailAddress: 'alertEmail'

// After
emailAddress: alertEmail
```

### Trap: `summarize` Changes What the Threshold Counts
**Problem:** `threshold: 5` doesn't trigger on "5 failed requests" — the alert wasn't behaving as expected.
**Cause:** Log Search Alert rules count the number of *rows returned by the query*, not raw log events. Because the query aggregates with `summarize ... by StatusCode, OperationName`, each row represents one status/operation combination, not one failed request.
**Fix:** No code change — documented as intended behavior. `threshold: 5` means 5 distinct (StatusCode, OperationName) combinations within the 5-minute window, not 5 raw failures.

## Screenshots

![Workspace Overview](screenshots/workspace-overview.png)
![Alert Rule Config](screenshots/alert-rule-config.png)
![Action Group Setup](screenshots/action-group.png)

## Notes & Limitations

- Only `StorageRead` operations are captured — writes and deletes are not logged or monitored.
- The alert threshold counts distinct StatusCode/OperationName combinations per evaluation window, not raw failed-request counts (see Traps & Fixes above).