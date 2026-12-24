import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import 'qr_design_config.dart';

/// Immutable domain model representing a dynamic QR link in Cloud Firestore.
@immutable
class QrLink {
  const QrLink({
    required this.slug,
    required this.ownerId,
    required this.title,
    required this.webUrl,
    required this.iosUrl,
    required this.androidUrl,
    required this.isActive,
    required this.totalScans,
    required this.iosScans,
    required this.androidScans,
    this.design = const QrDesignConfig(),
    this.createdAt,
    this.updatedAt,
  });

  final String slug;
  final String ownerId;
  final String title;
  final String webUrl;
  final String iosUrl;
  final String androidUrl;
  final bool isActive;
  final int totalScans;
  final int iosScans;
  final int androidScans;
  final QrDesignConfig design;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get redirectUrl {
    final base = AppConfig.redirectBaseUrl.endsWith('/')
        ? AppConfig.redirectBaseUrl.substring(
            0,
            AppConfig.redirectBaseUrl.length - 1,
          )
        : AppConfig.redirectBaseUrl;
    return '$base/$slug';
  }

  QrLink copyWith({
    String? title,
    String? webUrl,
    String? iosUrl,
    String? androidUrl,
    bool? isActive,
    int? totalScans,
    int? iosScans,
    int? androidScans,
    QrDesignConfig? design,
    DateTime? updatedAt,
  }) {
    return QrLink(
      slug: slug,
      ownerId: ownerId,
      title: title ?? this.title,
      webUrl: webUrl ?? this.webUrl,
      iosUrl: iosUrl ?? this.iosUrl,
      androidUrl: androidUrl ?? this.androidUrl,
      isActive: isActive ?? this.isActive,
      totalScans: totalScans ?? this.totalScans,
      iosScans: iosScans ?? this.iosScans,
      androidScans: androidScans ?? this.androidScans,
      design: design ?? this.design,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toExportJson() {
    return {
      'slug': slug,
      'redirectUrl': redirectUrl,
      'title': title,
      'webUrl': webUrl,
      'iosUrl': iosUrl,
      'androidUrl': androidUrl,
      'isActive': isActive,
      'anonymousScanCounters': {
        'totalScans': totalScans,
        'iosScans': iosScans,
        'androidScans': androidScans,
      },
      'design': design.toMap(),
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is QrLink &&
            other.slug == slug &&
            other.ownerId == ownerId &&
            other.title == title &&
            other.webUrl == webUrl &&
            other.iosUrl == iosUrl &&
            other.androidUrl == androidUrl &&
            other.isActive == isActive &&
            other.totalScans == totalScans &&
            other.iosScans == iosScans &&
            other.androidScans == androidScans &&
            other.design == design &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt);
  }

  @override
  int get hashCode => Object.hash(
        slug,
        ownerId,
        title,
        webUrl,
        iosUrl,
        androidUrl,
        isActive,
        totalScans,
        iosScans,
        androidScans,
        design,
        createdAt,
        updatedAt,
      );
}
