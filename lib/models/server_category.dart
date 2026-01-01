class ServerCategory {
  final String id;
  final String name;
  final String icon;
  final String description;
  final List<String> serverIds;

  const ServerCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
    required this.serverIds,
  });

  static List<ServerCategory> getDefaultCategories() {
    return [
      ServerCategory(
        id: 'fastest',
        name: 'Fastest',
        icon: '⚡',
        description: 'Connect to the fastest server',
        serverIds: ['us-1', 'uk-1', 'de-1'],
      ),
      ServerCategory(
        id: 'p2p',
        name: 'P2P',
        icon: '🔄',
        description: 'Optimized for file sharing',
        serverIds: ['nl-1', 'de-2', 'us-2'],
      ),
      ServerCategory(
        id: 'streaming',
        name: 'Streaming',
        icon: '🎬',
        description: 'Optimized for streaming services',
        serverIds: ['us-3', 'uk-2', 'jp-1'],
      ),
      ServerCategory(
        id: 'gaming',
        name: 'Gaming',
        icon: '🎮',
        description: 'Low latency for gaming',
        serverIds: ['sg-1', 'jp-2', 'us-4'],
      ),
      ServerCategory(
        id: 'double_vpn',
        name: 'Double VPN',
        icon: '🔒',
        description: 'Extra security with double encryption',
        serverIds: ['se-1', 'ch-1', 'is-1'],
      ),
      ServerCategory(
        id: 'dedicated_ip',
        name: 'Dedicated IP',
        icon: '🏢',
        description: 'Your own dedicated IP address',
        serverIds: ['us-5', 'uk-3', 'de-3'],
      ),
    ];
  }
}
