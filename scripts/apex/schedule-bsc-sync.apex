// Schedules the BSC Schedules sync 4 times a day (time zone of the user who runs this)
System.schedule('BSC Schedules Sync 02:30', '0 30 2 * * ?', new BSDSyncBscSchedulesBatch());
System.schedule('BSC Schedules Sync 08:30', '0 30 8 * * ?', new BSDSyncBscSchedulesBatch());
System.schedule('BSC Schedules Sync 14:30', '0 30 14 * * ?', new BSDSyncBscSchedulesBatch());
System.schedule('BSC Schedules Sync 20:30', '0 30 20 * * ?', new BSDSyncBscSchedulesBatch());
