param location string = resourceGroup().location
param workspaceName string = 'log-analytics-workspace'
param storageAccountName string = 'storagelogsloganalytics'
param actionGroupName string = 'ag-monitoring-alerts'
param scheduledQueryName string = 'alert-storage-error-rate'
param alertEmail string

resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: workspaceName
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
  }
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  sku: {
    name: 'Standard_RAGRS'
  }
  kind: 'StorageV2'
  properties: {
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
}

resource diagSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: blobService
  name: 'send-to-loganalytics'
  properties: {
    workspaceId: logAnalyticsWorkspace.id
    logs: [
      {
        category: 'StorageRead'
        enabled: true
      }
    ]
  }
}

resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: actionGroupName
  location: 'global'
  properties: {
    groupShortName: 'ActionGroup'
    enabled: true
    emailReceivers: [
      {
        name: 'alert'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
    eventHubReceivers: []
  }
}

resource scheduledQueryRule 'Microsoft.Insights/scheduledQueryRules@2021-08-01' = {
  name: scheduledQueryName
  location: location
  kind: 'LogAlert'
  properties: {
    criteria: {
      allOf: [
        {
          operator: 'GreaterThanOrEqual'
          query: ''' StorageBlobLogs
| where toint(StatusCode) < 200 or toint(StatusCode) >= 300
| summarize Anzahl = count() by StatusCode, OperationName
| order by Anzahl desc'''
          threshold: 5
          timeAggregation: 'Count'
        }
      ]
    }
    enabled: true
    evaluationFrequency: 'PT5M'
    scopes: [
      logAnalyticsWorkspace.id
    ]
    severity: 3
    skipQueryValidation: false
    windowSize: 'PT5M'
  }
}