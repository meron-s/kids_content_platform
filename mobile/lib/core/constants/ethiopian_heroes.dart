import 'package:flutter/material.dart';
import '../localization/translations.dart';

/// Cultural model representing Ethiopian heroes for kids avatars
class EthiopianHero {
  final String id;
  final String avatarUrl;
  final Color badgeColor;

  const EthiopianHero({
    required this.id,
    required this.avatarUrl,
    required this.badgeColor,
  });

  String localizedName(AppStrings tr) => tr.get('hero_${id}_name');
  String localizedTitle(AppStrings tr) => tr.get('hero_${id}_title');
}

class EthiopianHeroes {
  static const List<EthiopianHero> all = [
    EthiopianHero(
      id: 'menelik',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Menelik',
      badgeColor: Color(0xFF2E7D32),
    ),
    EthiopianHero(
      id: 'taytu',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Taytu',
      badgeColor: Color(0xFFF9A825),
    ),
    EthiopianHero(
      id: 'tewodros',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Tewodros',
      badgeColor: Color(0xFFC62828),
    ),
    EthiopianHero(
      id: 'abebe',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Abebe',
      badgeColor: Color(0xFF1565C0),
    ),
    EthiopianHero(
      id: 'derartu',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Derartu',
      badgeColor: Color(0xFF6A1B9A),
    ),
    EthiopianHero(
      id: 'belay',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Belay',
      badgeColor: Color(0xFF00838F),
    ),
    EthiopianHero(
      id: 'abdisa',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Abdisa',
      badgeColor: Color(0xFFD84315),
    ),
    EthiopianHero(
      id: 'makeda',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Makeda',
      badgeColor: Color(0xFF8E24AA),
    ),
    EthiopianHero(
      id: 'yaqob',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Yaqob',
      badgeColor: Color(0xFF37474F),
    ),
    EthiopianHero(
      id: 'anbessa',
      avatarUrl: 'https://api.dicebear.com/7.x/adventurer/png?seed=Anbessa',
      badgeColor: Color(0xFFEF6C00),
    ),
  ];
}
