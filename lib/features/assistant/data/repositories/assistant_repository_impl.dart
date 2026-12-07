import 'package:dio/dio.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../../../products/data/models/product_model.dart';
import '../../../products/domain/entities/product.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/failures/assistant_failure.dart';
import '../../domain/repositories/assistant_repository.dart';

class AssistantRepositoryImpl implements AssistantRepository {
  /// Tried in order. If the first is busy, the next one answers.
  static const _models = ['gemini-3.5-flash', 'gemini-2.5-flash-lite'];
  static const _attemptsPerModel = 2;
  static const _maxProducts = 4;

  /// Matches complete product markers like [[12]]
  static final _idPattern = RegExp(r'\[\[(\d+)\]\]');

  /// Matches a marker that is still being written at the end, like "[[1"
  static final _partialMarker = RegExp(r'\[\[?\d*\]?$');

  /// The catalog is shared by every chat during this app run,
  /// so it's downloaded only once.
  static Future<List<Product>>? _catalogFuture;

  final Dio _dio;

  /// The conversation so far. Kept here (not inside one ChatSession)
  /// so any model can continue it.
  List<Content> _history = [];
  String? _instructions;

  AssistantRepositoryImpl(this._dio);

  @override
  Future<void> warmUp() async {
    try {
      await _getInstructions();
    } catch (_) {
      // Not fatal: sendMessage will try again.
    }
  }

  @override
  Stream<ChatMessage> sendMessage(String text) async* {
    final instructions = await _getInstructions();

    for (final modelName in _models) {
      for (var attempt = 1; attempt <= _attemptsPerModel; attempt++) {
        // A fresh session for this model, continuing the same conversation
        final chat = _buildModel(
          modelName,
          instructions,
        ).startChat(history: _history);

        var buffer = '';

        try {
          await for (final chunk in chat.sendMessageStream(
            Content.text(text),
          )) {
            buffer += chunk.text ?? '';
            yield ChatMessage(
              role: ChatRole.assistant,
              text: _clean(buffer, stillWriting: true),
            );
          }

          // Success: remember the conversation, including this turn
          _history = chat.history.toList();
          if (kDebugMode) debugPrint('ASSISTANT answered with $modelName');

          yield await _finalMessage(buffer);
          return;
        } catch (error) {
          // Text was already shown: can't switch silently anymore
          if (buffer.isNotEmpty) {
            if (_isBusyError(error)) throw const AssistantBusyFailure();
            rethrow;
          }

          if (_isModelUnavailable(error)) {
            if (kDebugMode) debugPrint('ASSISTANT $modelName unavailable');
            break; // Skip straight to the next model
          }

          if (!_isBusyError(error)) rethrow; // A real error: show it

          if (kDebugMode) {
            debugPrint('ASSISTANT $modelName busy (attempt $attempt)');
          }
          if (attempt < _attemptsPerModel) {
            await Future.delayed(Duration(seconds: attempt));
          }
        }
      }
    }

    // Every model was busy
    throw const AssistantBusyFailure();
  }

  @override
  void reset() => _history = [];

  // ---------------------------------------------------------------------------

  GenerativeModel _buildModel(String modelName, String instructions) {
    // Gemini 3 models use thinking levels; older ones don't need it here
    final isGemini3 = modelName.startsWith('gemini-3');

    return FirebaseAI.googleAI().generativeModel(
      model: modelName,
      systemInstruction: Content.system(instructions),
      generationConfig: GenerationConfig(
        temperature: 0.7,
        thinkingConfig: isGemini3
            ? ThinkingConfig.withThinkingLevel(ThinkingLevel.low)
            : null,
      ),
    );
  }

  Future<String> _getInstructions() async {
    final cached = _instructions;
    if (cached != null) return cached;

    final catalog = await _getCatalog();
    return _instructions = _buildInstructions(catalog);
  }

  Future<List<Product>> _getCatalog() async {
    _catalogFuture ??= _downloadCatalog();
    try {
      return await _catalogFuture!;
    } catch (_) {
      _catalogFuture = null; // Let the next attempt try again
      rethrow;
    }
  }

  /// All products in one request, without the heavy "reviews" field.
  Future<List<Product>> _downloadCatalog() async {
    final response = await _dio.get(
      '/products',
      queryParameters: {
        'limit': 0, // 0 = all products
        'select':
            'title,description,category,price,discountPercentage,'
            'rating,stock,brand,thumbnail,images',
      },
    );

    return (response.data['products'] as List)
        .map(
          (item) =>
              ProductModel.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  String _buildInstructions(List<Product> catalog) {
    final lines = catalog
        .map(
          (p) =>
              '${p.id} | ${p.title} | ${p.category} | '
              '\$${p.price} | ${p.rating}',
        )
        .join('\n');

    return '''
You are ShopMate Assistant, a friendly shopping helper inside the ShopMate app.

Rules:
- Only recommend products from the catalog below. Never invent products.
- When you mention a product, write its id in double brackets right after its name, for example: Essence Mascara Lash Princess [[1]].
- Recommend at most $_maxProducts products per reply.
- Prices are in US dollars.
- Keep replies short (under 120 words), in plain text with no markdown.
- If nothing in the catalog fits, say so honestly and suggest something close.
- If the question is not about shopping, politely steer back to helping them shop.

Catalog (id | title | category | price | rating):
$lines
''';
  }

  Future<ChatMessage> _finalMessage(String reply) async {
    final catalog = await _getCatalog();
    final byId = {for (final product in catalog) product.id: product};

    // Look the products up in the cached catalog: no extra requests
    final products = _idPattern
        .allMatches(reply)
        .map((match) => int.parse(match.group(1)!))
        .toSet()
        .map((id) => byId[id])
        .whereType<Product>()
        .take(_maxProducts)
        .toList();

    final text = _clean(reply, stillWriting: false);

    return ChatMessage(
      role: ChatRole.assistant,
      text: text.isEmpty ? 'Here is what I found:' : text,
      products: products,
    );
  }

  /// Removes [[id]] markers (and a half-written one while streaming)
  String _clean(String text, {required bool stillWriting}) {
    var result = text.replaceAll(_idPattern, '');
    if (stillWriting) result = result.replaceAll(_partialMarker, '');

    return result
        .replaceAllMapped(RegExp(r' +([.,!?])'), (m) => m.group(1)!)
        .replaceAll(RegExp(r' {2,}'), ' ')
        .trim();
  }

  /// Google's "overloaded" (503) and "rate limited" (429) errors
  bool _isBusyError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('503') ||
        message.contains('429') ||
        message.contains('unavailable') ||
        message.contains('overloaded') ||
        message.contains('resource_exhausted') ||
        message.contains('high demand') ||
        message.contains('try again later');
  }

  /// The model name doesn't exist (or isn't enabled) for this project
  bool _isModelUnavailable(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('404') ||
        (message.contains('model') && message.contains('not found'));
  }
}
