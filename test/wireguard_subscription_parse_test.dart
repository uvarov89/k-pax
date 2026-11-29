import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_vpn/core/models/tunnel_node.dart';
import 'package:pulse_vpn/core/services/subscription_link.dart';

void main() {
  const priv = 'YNXtAzepDqRv9H52osJVDQnznT5AM11eCK3ESpwSt04=';
  const pub = 'Z1XXLsKYkYxuiYjJIkRvtIKFepCYHTgON+GwPq7SOV4=';

  test('parses wireguard:// query link', () {
    final link =
        'wireguard://$priv@203.0.113.10:51820?publickey=$pub&address=10.66.66.2/32&mtu=1280#Germany';
    final profile = parseSubscription(link);
    final node = profile.nodes.single;
    expect(node.kind, TunnelKind.wireguard);
    expect(node.host, '203.0.113.10');
    expect(node.port, 51820);
    expect(node.outbound['type'], 'wireguard');
    expect(node.outbound['private_key'], priv);
    expect(node.outbound['peer_public_key'], pub);
    expect(node.outbound['local_address'], ['10.66.66.2/32']);
    expect(node.outbound['mtu'], 1280);
  });

  test('parses wg:// alias', () {
    final link = 'wg://$priv@1.2.3.4:51820?pubkey=$pub&ip=10.8.0.2';
    final node = parseSubscription(link).nodes.single;
    expect(node.kind, TunnelKind.wireguard);
    expect(node.outbound['server'], '1.2.3.4');
  });

  test('parses amneziawg:// with obfuscation query', () {
    final link =
        'amneziawg://$priv@203.0.113.55:51820?publickey=$pub&address=10.9.0.2/32&jc=4&jmin=40&jmax=70&s1=15&s2=18&h1=111&h2=222#AWG';
    final node = parseSubscription(link).nodes.single;
    expect(node.kind, TunnelKind.amneziaWg);
    expect(node.outbound['type'], 'amneziawg');
    expect(node.outbound['jc'], 4);
    expect(node.outbound['jmin'], 40);
    expect(node.outbound['jmax'], 70);
    expect(node.outbound['s1'], 15);
    expect(node.outbound['h1'], '111');
  });

  test('wireguard link with awg params upgrades kind', () {
    final link = 'wireguard://$priv@9.9.9.9:51820?publickey=$pub&jc=2&jmin=10&jmax=20';
    final node = parseSubscription(link).nodes.single;
    expect(node.kind, TunnelKind.amneziaWg);
    expect(node.outbound['type'], 'amneziawg');
  });

  test('parses sing-box wireguard outbound json', () {
    final body = jsonEncode({
      'outbounds': [
        {
          'type': 'wireguard',
          'tag': 'wg-de',
          'server': 'de.example.net',
          'server_port': 51820,
          'private_key': priv,
          'peer_public_key': pub,
          'local_address': ['10.66.66.2/32'],
          'mtu': 1280,
        },
      ],
    });
    final node = parseSubscription(body).nodes.single;
    expect(node.kind, TunnelKind.wireguard);
    expect(node.outbound['server_port'], 51820);
    expect(node.outbound['tag'], 'proxy');
  });

  test('parses sing-box amneziawg json with awg block', () {
    final body = jsonEncode({
      'outbounds': [
        {
          'type': 'awg',
          'tag': 'awg-fi',
          'server': 'fi.example.net',
          'server_port': 51820,
          'private_key': priv,
          'peer_public_key': pub,
          'local_address': ['10.70.0.2/32'],
          'awg': {'jc': 4, 'jmin': 40, 'jmax': 70, 's1': 12, 'h1': '99'},
        },
      ],
    });
    final node = parseSubscription(body).nodes.single;
    expect(node.kind, TunnelKind.amneziaWg);
    expect(node.outbound['type'], 'amneziawg');
    expect(node.outbound['jc'], 4);
    expect(node.outbound['h1'], '99');
  });
}