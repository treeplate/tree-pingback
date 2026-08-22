import 'package:tree_pingback/tree_pingback.dart';

void main(List<String> arguments) async {
  for (String link in (await extractReferences('https://ln.hixie.ch/?start=1033171507&count=1'))) {
    String? pingbackServer = await discoverServer(link);
    if (pingbackServer != null) {
      print('$link: $pingbackServer');
    }
  }
  print('finished');
}
