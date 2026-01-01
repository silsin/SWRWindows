import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Core
import '../api/ivpn_api_client.dart';
import '../constants/api_endpoints.dart';
import '../../config/environment_config.dart';

// Services
import '../../data/services/ivpn_api_service.dart';

// Repositories
import '../../data/repositories/session_repository.dart';
import '../../data/repositories/servers_repository.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/repositories/favorites_repository.dart';

// Providers
import '../../providers/session_provider.dart';
import '../../providers/servers_provider.dart';
import '../../providers/account_provider.dart';
import '../../providers/favorites_provider.dart';

/// Helper to configure all providers
class ProviderSetup {
  static List<SingleChildWidget> getProviders() {
    // 1. Core Services (Independent)
    const secureStorage = FlutterSecureStorage();
    final apiClient = IvpnApiClient(baseUrl: EnvironmentConfig.baseUrl);
    final apiService = IvpnApiService(apiClient);

    // 2. Repositories (Depend on Services)
    final sessionRepository = SessionRepository(apiService, secureStorage);
    // API key is supplied internally by IvpnApiService for SWR panel endpoints.
    final serversRepository = ServersRepository(apiService, ApiEndpoints.apiKey, secureStorage);
    final accountRepository = AccountRepository(apiService, ApiEndpoints.apiKey, secureStorage);
    final favoritesRepository = FavoritesRepository(apiService, secureStorage);

    return [
      // 3. Providers (Depend on Repositories)
      ChangeNotifierProvider<SessionProvider>(
        create: (_) => SessionProvider(sessionRepository),
      ),
      ChangeNotifierProvider<ServersProvider>(
        create: (_) => ServersProvider(serversRepository),
      ),
      ChangeNotifierProvider<AccountProvider>(
        create: (_) => AccountProvider(accountRepository),
      ),
      ChangeNotifierProvider<FavoritesProvider>(
        create: (_) => FavoritesProvider(favoritesRepository, serversRepository),
      ),
    ];
  }
}
