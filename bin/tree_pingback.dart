
import 'package:tree_pingback/tree_pingback.dart';

void main(List<String> arguments) async {
  print(await ping('cat', 'https://ln.hixie.ch/?start=1761249101&count=1'));
}
