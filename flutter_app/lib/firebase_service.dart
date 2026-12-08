import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'firebase_options.dart';

enum OperationType {
  create('create'),
  update('update'),
  delete('delete'),
  list('list'),
  get('get'),
  write('write');

  final String value;
  const OperationType(this.value);
}

class FirestoreProviderInfo {
  final String providerId;
  final String? displayName;
  final String? email;
  final String? photoUrl;

  const FirestoreProviderInfo({
    required this.providerId,
    this.displayName,
    this.email,
    this.photoUrl,
  });

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'displayName': displayName,
        'email': email,
        'photoUrl': photoUrl,
      };
}

class FirestoreAuthInfo {
  final String? userId;
  final String? email;
  final bool? emailVerified;
  final bool? isAnonymous;
  final String? tenantId;
  final List<FirestoreProviderInfo> providerInfo;

  const FirestoreAuthInfo({
    this.userId,
    this.email,
    this.emailVerified,
    this.isAnonymous,
    this.tenantId,
    required this.providerInfo,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'email': email,
        'emailVerified': emailVerified,
        'isAnonymous': isAnonymous,
        'tenantId': tenantId,
        'providerInfo': providerInfo.map((p) => p.toJson()).toList(),
      };
}

class FirestoreErrorInfo implements Exception {
  final String error;
  final OperationType operationType;
  final String? path;
  final FirestoreAuthInfo authInfo;

  const FirestoreErrorInfo({
    required this.error,
    required this.operationType,
    required this.path,
    required this.authInfo,
  });

  Map<String, dynamic> toJson() => {
        'error': error,
        'authInfo': authInfo.toJson(),
        'operationType': operationType.value,
        'path': path,
      };

  @override
  String toString() => jsonEncode(toJson());
}

/// Initializes Firebase Core, FirebaseAuth, GoogleSignIn, and named Cloud Firestore DB
/// matching src/firebase.ts.
class FirebaseService {
  FirebaseService._();

  static final FirebaseService instance = FirebaseService._();

  bool _initialized = false;
  late final GoogleSignIn googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? DefaultFirebaseOptions.oAuthClientId : null,
    serverClientId: kIsWeb ? null : DefaultFirebaseOptions.oAuthClientId,
    scopes: const ['email', 'profile'],
  );

  FirebaseAuth get auth => FirebaseAuth.instance;

  /// Connects strictly to the configured Cloud Firestore database
  /// ([DefaultFirebaseOptions.databaseId]) on project [DefaultFirebaseOptions.projectId].
  FirebaseFirestore get db => FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: DefaultFirebaseOptions.databaseId,
      );

  Future<void> initialize() async {
    if (_initialized) return;
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    try {
      db.settings = const Settings(persistenceEnabled: true);
    } catch (_) {
      // Ignore if Firestore settings were already locked before initialization
    }
    _initialized = true;
    await testConnection();
  }

  Future<void> testConnection() async {
    try {
      await db
          .collection('test')
          .doc('connection')
          .get(const GetOptions(source: Source.server));
    } catch (error) {
      final msg = error.toString().toLowerCase();
      if (msg.contains('offline') || msg.contains('unavailable')) {
        debugPrint(
          'Please check your Firebase configuration for project '
          '${DefaultFirebaseOptions.projectId}. Firestore client is offline.',
        );
      }
    }
  }

  Never handleFirestoreError(
    Object error,
    OperationType operationType,
    String? path,
  ) {
    final currentUser = auth.currentUser;
    final info = FirestoreErrorInfo(
      error: error.toString(),
      operationType: operationType,
      path: path,
      authInfo: FirestoreAuthInfo(
        userId: currentUser?.uid,
        email: currentUser?.email,
        emailVerified: currentUser?.emailVerified,
        isAnonymous: currentUser?.isAnonymous,
        tenantId: currentUser?.tenantId,
        providerInfo: currentUser?.providerData
                .map(
                  (p) => FirestoreProviderInfo(
                    providerId: p.providerId,
                    displayName: p.displayName,
                    email: p.email,
                    photoUrl: p.photoURL,
                  ),
                )
                .toList() ??
            const [],
      ),
    );
    final encoded = info.toString();
    debugPrint('Firestore Error: $encoded');
    throw Exception(encoded);
  }
}

final firebaseService = FirebaseService.instance;
