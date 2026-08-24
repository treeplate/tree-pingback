import 'package:tree_pingback/tree_pingback.dart';

void main(List<String> arguments) async {
  if (arguments.length != 1) {
    print('This tool takes one argument: the URI to be scanned.');
    return;
  }
  for (String link in (await extractReferences(arguments.single))) {
    String? pingbackServer = await discoverServer(link);
    if (pingbackServer != null) {
      print('discovered server $link: $pingbackServer');
      ping(arguments.single, link);
    } else {
      print('link $link is not pingback-enabled');
    }
  }
  print('finished');
}
