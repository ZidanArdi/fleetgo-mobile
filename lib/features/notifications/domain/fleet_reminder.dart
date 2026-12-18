enum ReminderType {
  maintenanceDue('maintenance', 'Service Schedule'),
  vehicleTaxDue('vehicle_tax', 'Vehicle Tax'),
  driverLicenseDue('driver_license', 'SIM Expiry'),
  scheduledTrip('scheduled_trip', 'Scheduled Trip');

  const ReminderType(this.value, this.label);

  final String value;
  final String label;
}

class FleetReminder {
  const FleetReminder({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.dueAt,
    required this.daysRemaining,
    required this.routePath,
  });

  final int id;
  final ReminderType type;
  final String title;
  final String body;
  final DateTime dueAt;
  final int daysRemaining;
  final String routePath;

  bool get isOverdue => daysRemaining < 0;
}
