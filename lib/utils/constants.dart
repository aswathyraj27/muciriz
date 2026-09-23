class Routes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const register = '/register';
  static const otp = '/otp';
  static const home = '/home';
  static const cart = '/cart';
  static const orders = '/orders';
  static const offers = '/offers';
  static const profile = '/profile';
  static const confirmation = '/cart/confirmation';
  static const notifications = '/notifications';
  static const settings = '/profile/settings';
  static const privacy = '/privacy';
  static const terms = '/terms';
  static const about = '/about';
  static const connectionError = '/connection-error';
}

const List<String> deliveryTimeSlots = [
  '7:00 AM - 10:00 AM (Early Bird)',
  '10:00 AM - 1:00 PM (Midday Chill)',
  '4:00 PM - 7:00 PM (Sunset Freshness)',
];

// Local backend configurations:
// - 'http://192.168.1.77:3000' works for physical devices on local Wi-Fi and Android emulator
// - 'http://10.0.2.2:3000' works for Android emulator default loopback
// - 'http://127.0.0.1:3000' or 'http://localhost:3000' works with `adb reverse tcp:3000 tcp:3000` or web/desktop
const String localUrl = 'http://192.168.1.77:3000';
const String prodUrl = 'https://api.muciriz.in';

// Set to true to route API requests to local backend, false for production
const bool useLocalBackend = false;

String get apiBaseUrl {
  if (useLocalBackend) {
    return localUrl;
  }
  return prodUrl;
}

