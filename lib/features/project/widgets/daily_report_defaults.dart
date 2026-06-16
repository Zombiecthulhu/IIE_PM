import '../../../data/weather_repository.dart';
import '../../../models/employee.dart';
import '../../../models/field_sign_in.dart';
import '../../../models/project.dart';
import '../../../state/auth_state.dart';

/// Default site work window shown on new daily reports.
String defaultDailyReportWorkHours() => '7:00 AM - 5:30 PM';

/// Resolve the logged-in user to an [Employee] row when possible.
Employee? employeeForAuth(AuthState auth, List<Employee> employees) {
  final id = auth.employeeId;
  if (id != null) {
    for (final e in employees) {
      if (e.id == id) return e;
    }
  }

  final name = auth.employeeName.trim().toLowerCase();
  if (name.isNotEmpty) {
    for (final e in employees) {
      if (e.name.trim().toLowerCase() == name) return e;
      final full = '${e.firstName} ${e.lastName}'.trim().toLowerCase();
      if (full.isNotEmpty && full == name) return e;
    }
  }

  final email = auth.email.trim().toLowerCase();
  if (email.isNotEmpty) {
    for (final e in employees) {
      if (e.email.trim().toLowerCase() == email) return e;
    }
  }
  return null;
}

/// Unique employee ids with a field sign-in on [workDateYmd].
Set<int> crewIdsFromSignIns(List<FieldSignIn> signIns) {
  final ids = <int>{};
  for (final s in signIns) {
    if (s.employeeId > 0) ids.add(s.employeeId);
  }
  return ids;
}

/// Geocode the project city/state and return current conditions for the form.
Future<({String weather, String temperature})?> loadProjectWeather({
  required WeatherRepository repository,
  required Project project,
}) async {
  final location = await repository.searchProjectLocation(
    city: project.city,
    state: project.state,
  );
  if (location == null) return null;

  final forecast = await repository.fetchForecast(location, days: 1);
  return (
    weather: forecast.description,
    temperature: '${forecast.temperatureF.round()}°F',
  );
}