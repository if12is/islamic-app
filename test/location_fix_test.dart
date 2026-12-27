import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/location_guess_banner.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone whose answers the test decides.
class _FakePhone extends GeolocatorPlatform {
  _FakePhone({
    this.servicesOn = true,
    this.permission = LocationPermission.whileInUse,
    this.afterRequest,
    this.last,
    this.fresh,
  });

  bool servicesOn;
  LocationPermission permission;
  LocationPermission? afterRequest;
  Position? last;
  Position? fresh;
  int fixAttempts = 0;
  int requests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => servicesOn;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    permission = afterRequest ?? permission;
    return permission;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => last;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    fixAttempts++;
    final position = fresh;
    if (position == null) {
      throw Exception('no signal');
    }
    return position;
  }
}

Position _at(double lat, double lon, {Duration age = Duration.zero}) =>
    Position(
      latitude: lat,
      longitude: lon,
      timestamp: DateTime.now().subtract(age),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

Future<UserCoordinates> _locate(
  _FakePhone phone, {
  Map<String, Object> stored = const {},
  bool welcomed = true,
}) async {
  SharedPreferences.setMockInitialValues({
    AppConstants.isFirstLaunchKey: !welcomed,
    ...stored,
  });
  await initializeThemeProvider();
  resetLocationStateForTests();
  GeolocatorPlatform.instance = phone;

  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container.read(currentLocationCoordinatesProvider.future);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Finding the user', () {
    test('a recent position the phone already has is used as it is', () async {
      final phone = _FakePhone(last: _at(30.0444, 31.2357));
      final result = await _locate(phone);

      expect(result.source, LocationSource.gps);
      expect(result.latitude, closeTo(30.0444, 1e-6));
      expect(result.isGuess, isFalse);
      // No cold GPS start was needed.
      expect(phone.fixAttempts, 0);
    });

    test('behind the welcome pages it does not ask by itself', () async {
      final phone = _FakePhone(
        permission: LocationPermission.denied,
        afterRequest: LocationPermission.whileInUse,
        last: _at(30.0444, 31.2357),
      );
      final result = await _locate(phone, welcomed: false);

      expect(phone.requests, 0);
      expect(result.issue, LocationIssue.denied);
    });

    test('the place found is remembered for the next launch', () async {
      final phone = _FakePhone(last: _at(24.7136, 46.6753));
      await _locate(phone);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble(AppConstants.userLatitudeKey), 24.7136);
      expect(savedUserCoordinates()?.longitude, 46.6753);
    });

    test('a stale position waits for a fresh one, and loses to it', () async {
      final phone = _FakePhone(
        last: _at(31.0, 30.0, age: const Duration(days: 3)),
        fresh: _at(21.4225, 39.8262),
      );
      final result = await _locate(phone);

      expect(result.latitude, closeTo(21.4225, 1e-6));
      expect(phone.fixAttempts, greaterThan(0));
    });

    test('a stale position still beats nothing when no fix arrives', () async {
      final phone = _FakePhone(
        last: _at(33.5138, 36.2765, age: const Duration(days: 3)),
      );
      final result = await _locate(phone);

      expect(result.isGuess, isFalse);
      expect(result.latitude, closeTo(33.5138, 1e-6));
    });

    test('permission asked for once is used when it is given', () async {
      final phone = _FakePhone(
        permission: LocationPermission.denied,
        afterRequest: LocationPermission.whileInUse,
        last: _at(25.2048, 55.2708),
      );
      final result = await _locate(phone);

      expect(phone.requests, 1);
      expect(result.isGuess, isFalse);
    });
  });

  group('Saying so when it cannot', () {
    test('location switched off is named, not hidden', () async {
      final result = await _locate(_FakePhone(servicesOn: false));

      expect(result.isGuess, isTrue);
      expect(result.issue, LocationIssue.servicesOff);
    });

    test('a refused permission is named', () async {
      final result = await _locate(
        _FakePhone(permission: LocationPermission.denied),
      );

      expect(result.isGuess, isTrue);
      expect(result.issue, LocationIssue.denied);
    });

    test('a permission refused for good is named differently', () async {
      final result = await _locate(
        _FakePhone(permission: LocationPermission.deniedForever),
      );

      expect(result.issue, LocationIssue.deniedForever);
    });

    test('no signal at all is a guess that says why', () async {
      final phone = _FakePhone();
      final result = await _locate(phone);

      expect(result.isGuess, isTrue);
      expect(result.issue, LocationIssue.noFix);
      // Both routes were tried before giving up.
      expect(phone.fixAttempts, greaterThanOrEqualTo(1));
    });

    test('a saved place is never replaced by a guess', () async {
      final result = await _locate(
        _FakePhone(servicesOn: false),
        stored: {
          AppConstants.userLatitudeKey: 30.0444,
          AppConstants.userLongitudeKey: 31.2357,
        },
      );

      expect(result.isGuess, isFalse);
      expect(result.latitude, 30.0444);
    });

    test('nothing saved on a first run means nothing to show yet', () async {
      SharedPreferences.setMockInitialValues({});
      await initializeThemeProvider();
      expect(savedUserCoordinates(), isNull);
    });
  });

  group('The banner', () {
    Widget app(UserCoordinates coordinates) {
      return ProviderScope(
        overrides: [
          currentLocationCoordinatesProvider.overrideWith(
            (ref) async => coordinates,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder:
              (context, child) => AppGlassScope(
                lightTokens: AppTokens.light,
                darkTokens: AppTokens.dark,
                child: child!,
              ),
          home: const Scaffold(body: LocationGuessBanner()),
        ),
      );
    }

    testWidgets('says why, when the times are not for the user', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const UserCoordinates(
            latitude: 31.0,
            longitude: 30.0,
            source: LocationSource.fallback,
            issue: LocationIssue.servicesOff,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تعذّر تحديد موقعك'), findsOneWidget);
      expect(find.textContaining('GPS'), findsOneWidget);
      expect(find.text('تشغيل الموقع'), findsOneWidget);
      expect(find.text('اختيار مدينة'), findsOneWidget);
    });

    testWidgets('stays out of the way when the place is real', (tester) async {
      await tester.pumpWidget(
        app(
          const UserCoordinates(
            latitude: 30.0,
            longitude: 31.0,
            source: LocationSource.gps,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تعذّر تحديد موقعك'), findsNothing);
    });
  });
}
