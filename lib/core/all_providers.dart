import 'package:microinvestment/src/Settings/CurrencyConvertor/currency_convertor_provider.dart';
import 'package:microinvestment/widgets/AddAssets/add_assets_provider.dart';
import 'package:microinvestment/widgets/AddWatchlists/add_watchlist_provider.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../src/SplashScreen/splash_provider.dart';
import '../authProvider/auth_provider.dart';
import '../browser/in_app_browser_provider.dart';
import '../src/socialActivity/tab/Friends/friends_provider.dart';
import '../src/socialActivity/tab/Users/users_provider.dart';
import '../src/socialActivity/tab/Requests/requests_provider.dart';
import '../src/NewsArticles/news_provider.dart';
import '../src/BottomBar/main_provider.dart';
import '../src/Settings/settings_provider.dart';
import '../src/Settings/Wallet/wallet_provider.dart';
import '../src/Auth/Registration/registration_provider.dart';
import '../src/Auth/Login/login_provider.dart';
import '../src/Auth/Login/ForgotPassword/forgot_password_provider.dart';
import '../src/Portfolio/portfolio_provider.dart';
import '../src/WatchList/watchlist_provider.dart';
import 'package:microinvestment/src/Biomatrics/biometric_provider.dart';


List<SingleChildWidget> allProviderList() {
  return [
    ChangeNotifierProvider(create: (_) => AuthProvider()),
    ChangeNotifierProvider(create: (_) => InAppBrowserProvider()),
    ChangeNotifierProvider(create: (_) => FriendsProvider()),
    ChangeNotifierProvider(create: (_) => UsersProvider()),
    ChangeNotifierProvider(create: (_) => RequestsProvider()),
    ChangeNotifierProvider(create: (_) => NewsProvider()),
    ChangeNotifierProvider(create: (_) => MainProvider()),
    ChangeNotifierProvider(create: (_) => SettingsProvider()),
    ChangeNotifierProvider(create: (_) => WalletProvider()),
    ChangeNotifierProvider(create: (_) => RegistrationProvider()),
    ChangeNotifierProvider(create: (_) => LoginProvider()),
    ChangeNotifierProvider(create: (_) => ForgotPasswordProvider()),
    ChangeNotifierProvider(create: (_) => BiometricProvider()),
    ChangeNotifierProvider(create: (_) => SplashProvider()),
    // AddAssetsProvider needs current userUid; wire it via AuthProvider
    ChangeNotifierProxyProvider<AuthProvider, AddAssetsProvider>(
      create: (_) => AddAssetsProvider(userUid: null),
      update: (_, authProvider, __) => AddAssetsProvider(userUid: authProvider.userUid),
    ),
    // CurrencyConvertorProvider depends on userUid for persistence
    ChangeNotifierProxyProvider<AuthProvider, CurrencyConvertorProvider>(
      create: (_) => CurrencyConvertorProvider(userUid: null),
      update: (_, authProvider, __) => CurrencyConvertorProvider(userUid: authProvider.userUid),
    ),
    ChangeNotifierProxyProvider<AuthProvider, PortfolioProvider>(
      create: (_) => PortfolioProvider(),
      update: (_, authProvider, portfolioProvider) {
        portfolioProvider?.setUserUid(authProvider.userUid);
        return portfolioProvider!;
      },
    ),
    ChangeNotifierProxyProvider<AuthProvider, WatchlistProvider>(
      create: (_) => WatchlistProvider(),
      update: (_, authProvider, watchlistProvider) {
        watchlistProvider?.setUserUid(authProvider.userUid);
        return watchlistProvider!;
      },
    ),
    ChangeNotifierProxyProvider<WatchlistProvider, AddWatchlistProvider>(
      create: (_) => AddWatchlistProvider(WatchlistProvider()),
      update: (_, watchlistProvider, __) => AddWatchlistProvider(watchlistProvider),
    ),
  ];
}
