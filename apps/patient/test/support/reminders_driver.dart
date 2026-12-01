import 'package:apnedoctors/features/reminders/reminders.dart';

/// Stands in for the phone's notifications: whether it allows them, and every set it was handed.
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.isAllowed = true, this.saysYes = true});
  bool isAllowed;
  bool saysYes;
  int asked = 0;
  final sets = <List<Reminder>>[];
  final shown = <Reminder>[];

  List<Reminder> get current => sets.isEmpty ? const [] : sets.last;

  @override
  Future<bool> allowed() async => isAllowed;

  @override
  Future<bool> ask() async {
    asked++;
    isAllowed = saysYes;
    return saysYes;
  }

  @override
  Future<void> replaceAll(List<Reminder> set) async => sets.add([...set]);

  @override
  Future<void> showNow(Reminder r) async => shown.add(r);
}
