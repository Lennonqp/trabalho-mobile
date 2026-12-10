import 'package:firebase_core/firebase_core.dart';

// Configuração do app web registrado no Firebase (projeto mobile-8797c).
// Esses dados não são senha, o Firebase deixa eles ficarem dentro do app.
// Quem protege o banco são as regras do Firestore.
class FirebaseConfig {
  static const FirebaseOptions opcoes = FirebaseOptions(
    apiKey: 'AIzaSyAHxzmA6hQlRP-crR9zIsdTkqRYSTfISgQ',
    authDomain: 'mobile-8797c.firebaseapp.com',
    projectId: 'mobile-8797c',
    storageBucket: 'mobile-8797c.firebasestorage.app',
    messagingSenderId: '961085208801',
    appId: '1:961085208801:web:3c09f7545248a89132dfa0',
    measurementId: 'G-1K3081955H',
  );
}
