import 'package:material_ui/material_ui.dart';

/// Picks an icon for a command based on the program it starts, so the
/// sidebar is easy to scan.
IconData iconForCommand(String command) {
  final trimmed = command.trimLeft();
  var program = trimmed.split(RegExp(r'\s+')).first.toLowerCase();
  if (program == 'sudo' || program == 'doas') {
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length > 1) program = parts[1].toLowerCase();
  }
  program = program.split(RegExp(r'[\\/]')).last.replaceAll('.exe', '');

  switch (program) {
    case 'git':
    case 'gh':
      return Icons.account_tree_outlined;
    case 'docker':
    case 'podman':
    case 'docker-compose':
      return Icons.directions_boat_outlined;
    case 'kubectl':
    case 'helm':
    case 'k9s':
      return Icons.hub_outlined;
    case 'npm':
    case 'npx':
    case 'yarn':
    case 'pnpm':
    case 'node':
    case 'bun':
    case 'deno':
      return Icons.javascript;
    case 'python':
    case 'python3':
    case 'py':
    case 'pip':
    case 'pip3':
    case 'uv':
    case 'poetry':
      return Icons.code;
    case 'cd':
    case 'mkdir':
    case 'rmdir':
    case 'pushd':
    case 'popd':
      return Icons.folder_outlined;
    case 'ls':
    case 'dir':
    case 'tree':
    case 'll':
    case 'get-childitem':
      return Icons.list_alt;
    case 'cat':
    case 'type':
    case 'less':
    case 'more':
    case 'head':
    case 'tail':
    case 'nano':
    case 'vim':
    case 'nvim':
    case 'vi':
    case 'code':
    case 'notepad':
      return Icons.description_outlined;
    case 'grep':
    case 'rg':
    case 'find':
    case 'findstr':
    case 'fd':
    case 'select-string':
      return Icons.search;
    case 'history':
      return Icons.history;
    case 'ssh':
    case 'scp':
    case 'sftp':
    case 'rsync':
    case 'curl':
    case 'wget':
    case 'ping':
    case 'ipconfig':
    case 'ifconfig':
    case 'ip':
    case 'netstat':
    case 'tracert':
    case 'traceroute':
      return Icons.lan_outlined;
    case 'clear':
    case 'cls':
    case 'clear-host':
      return Icons.cleaning_services_outlined;
    case 'rm':
    case 'del':
    case 'rd':
    case 'remove-item':
      return Icons.delete_outline;
    case 'cargo':
    case 'make':
    case 'cmake':
    case 'gradle':
    case 'gradlew':
    case 'mvn':
    case 'dotnet':
    case 'go':
    case 'flutter':
    case 'dart':
      return Icons.build_outlined;
    case 'apt':
    case 'apt-get':
    case 'dnf':
    case 'yum':
    case 'pacman':
    case 'brew':
    case 'winget':
    case 'choco':
    case 'scoop':
    case 'snap':
    case 'flatpak':
    case 'pkg':
      return Icons.inventory_2_outlined;
    case 'top':
    case 'htop':
    case 'btop':
    case 'ps':
    case 'tasklist':
    case 'taskkill':
    case 'kill':
    case 'df':
    case 'du':
    case 'free':
    case 'systemctl':
    case 'getprop':
      return Icons.monitor_heart_outlined;
    case 'echo':
    case 'printf':
    case 'write-host':
      return Icons.chat_bubble_outline;
  }
  return Icons.terminal;
}
