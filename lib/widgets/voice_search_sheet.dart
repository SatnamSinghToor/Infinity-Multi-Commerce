// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for voice search sheet.

import 'dart:math' as math;

import 'package:infinity/l10n/app_localizations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_error.dart' as stt_error;

import '../models/product.dart';
import '../providers/product_provider.dart';
import '../services/voice_sound.dart';
import '../utils/constants.dart';
import 'app_network_image.dart';
import 'pressable.dart';

class VoiceSearchResult {
  final List<String> terms;

  final ImageSource? photoSource;

  const VoiceSearchResult.terms(this.terms) : photoSource = null;
  const VoiceSearchResult.photo(this.photoSource) : terms = const [];

  bool get photo => photoSource != null;
}

Future<VoiceSearchResult?> showVoiceSearchSheet(BuildContext context) async {
  const duration = Duration(milliseconds: 420);
  final l10n = AppLocalizations.of(context);
  final result = await showGeneralDialog<VoiceSearchResult>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.voiceClose,
    barrierColor: Colors.black54,
    transitionDuration: duration,
    pageBuilder: (_, __, ___) => const Material(
      type: MaterialType.transparency,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: _VoiceSearchSheet(),
      ),
    ),

    transitionBuilder: (context, animation, secondary, child) {
      final glide = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(glide),
        child: FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
            reverseCurve: const Interval(0.3, 1.0, curve: Curves.easeIn),
          ),
          child: child,
        ),
      );
    },
  );

  await Future<void>.delayed(duration);
  return result;
}

class _ListItem {
  final String text;
  final Product? match;

  const _ListItem(this.text, this.match);
}

class _VoiceSearchSheet extends StatefulWidget {
  const _VoiceSearchSheet();

  @override
  State<_VoiceSearchSheet> createState() => _VoiceSearchSheetState();
}

class _VoiceSearchSheetState extends State<_VoiceSearchSheet>
    with TickerProviderStateMixin {
  static _VoiceSearchSheetState? _activeState;

  static const _ink = Color(0xFF1B1B1B);

  static List<(String, String)> _tips(AppLocalizations l10n) => [
    ('🍅', l10n.voiceTipTomatoes),
    ('📷', l10n.voiceTipPhoto),
    ('🥛', l10n.voiceTipMilkEggs),
    ('🍪', l10n.voiceTipBiscuits),
  ];

  static final _splitter = RegExp(
    r'\s*(?:,|\band\b|\baur\b|\bplus\b|और)\s*',
    caseSensitive: false,
  );

  final _speech = stt.SpeechToText();
  final List<double> _levels = List.filled(30, 0.06, growable: true);
  final List<_ListItem> _items = [];

  bool _ready = false;
  bool _listening = false;

  bool _pickingPhoto = false;
  bool _finished = false;
  bool _gotSpeech = false;
  int _silentCycles = 0;
  String _heard = '';
  String? _problem;

  int _session = 0;

  bool _cycleOpen = false;
  bool _finalSeen = false;

  final Set<_ListItem> _leaving = {};

  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..forward();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  @override
  void dispose() {
    if (identical(_activeState, this)) _activeState = null;
    _speech.cancel();
    VoiceSound.end();
    _enter.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _activeState = this;
    _initSpeech().then((_) {
      if (mounted && _ready && !_listening && !_finished) _start();
    });
  }

  void _handleSpeechStatus(String status) {
    if (status == 'done' || status == 'notListening') _cycleEnded();
  }

  void _handleSpeechError(stt_error.SpeechRecognitionError error) {
    if (!mounted) return;
    final quiet =
        error.errorMsg == 'error_no_match' ||
        error.errorMsg == 'error_speech_timeout';
    if (quiet) {
      _cycleEnded();
      return;
    }

    final l10n = AppLocalizations.of(context);
    VoiceSound.end();
    setState(() {
      _listening = false;
      _problem = error.errorMsg == 'error_permission'
          ? l10n.voiceMicSettings
          : l10n.voiceStopped;
    });
  }

  Future<void> _initSpeech() async {
    final available = await _speech.initialize(
      onStatus: (status) => _activeState?._handleSpeechStatus(status),
      onError: (error) => _activeState?._handleSpeechError(error),
    );
    if (mounted) {
      setState(() {
        _ready = available;
        _problem = available
            ? null
            : AppLocalizations.of(context).voiceMicSettings;
      });
    }
  }

  Future<void> _start() async {
    if (!_ready) {
      final available = await _speech.initialize(
        onStatus: (status) => _activeState?._handleSpeechStatus(status),
        onError: (error) => _activeState?._handleSpeechError(error),
      );
      if (!available) {
        if (mounted) {
          final l10n = AppLocalizations.of(context);
          setState(() {
            _problem = l10n.voiceMicSettings;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _ready = true;
          _problem = null;
        });
      }
    }
    if (!mounted) return;
    setState(() {
      _listening = true;
      _heard = '';
      _silentCycles = 0;
      _gotSpeech = false;
    });
    await VoiceSound.begin();
    if (!mounted || !_listening || _finished) return;
    await _listenOnce();
  }

  Future<void> _listenOnce() async {
    final session = ++_session;
    _cycleOpen = true;
    _finalSeen = false;
    await _speech.listen(
      onResult: (result) {
        if (!mounted || session != _session || _finalSeen) return;
        setState(() => _heard = result.recognizedWords);
        if (result.finalResult) {
          _finalSeen = true;
          _commitHeard();
        }
      },
      onSoundLevelChange: (level) {
        if (!mounted) return;

        final normal = ((level + 2) / 12).clamp(0.06, 1.0).toDouble();
        setState(() {
          _levels.removeAt(0);
          _levels.add(normal);
        });
      },
      listenOptions: stt.SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.search,
      ),
    );
  }

  void _cycleEnded() {
    if (!mounted || !_listening || _finished) return;

    if (!_cycleOpen) return;
    _cycleOpen = false;
    final l10n = AppLocalizations.of(context);
    _commitHeard();
    _silentCycles = _gotSpeech ? 0 : _silentCycles + 1;
    _gotSpeech = false;
    if (_silentCycles >= 2) {
      VoiceSound.end();
      setState(() {
        _listening = false;
        if (_items.isEmpty) {
          _problem = l10n.voiceDidNotCatch;
        }
      });
      return;
    }
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted && _listening && !_finished) _listenOnce();
    });
  }

  void _commitHeard() {
    final text = _heard.trim();
    if (text.isEmpty) return;
    _heard = '';
    _gotSpeech = true;
    final phrases = text
        .split(_splitter)
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty);
    setState(() {
      for (final phrase in phrases) {
        final key = phrase.toLowerCase();
        final known = _items.any(
          (i) => !_leaving.contains(i) && i.text.toLowerCase() == key,
        );
        if (known) continue;
        _items.add(_ListItem(_capitalise(phrase), _matchFor(phrase)));
      }
    });
  }

  void _remove(_ListItem item) {
    if (_leaving.contains(item)) return;
    setState(() => _leaving.add(item));
    Future.delayed(_leaveDuration, () {
      if (!mounted) return;
      setState(() {
        _leaving.remove(item);
        _items.remove(item);
      });
    });
  }

  void _clearAll() {
    if (_listening) _cancelListening();
    final going = _items.where((i) => !_leaving.contains(i)).toList();
    if (going.isEmpty) return;
    setState(() => _leaving.addAll(going));
    Future.delayed(_leaveDuration, () {
      if (!mounted) return;
      setState(() {
        _items.removeWhere(going.contains);
        _leaving.removeAll(going);
      });
    });
  }

  static const _leaveDuration = Duration(milliseconds: 260);

  Future<void> _cancelListening() async {
    await _speech.cancel();
    await VoiceSound.end();
    if (mounted) {
      setState(() {
        _listening = false;
        _heard = '';
      });
    }
  }

  Future<void> _showProducts() async {
    if (_finished) return;
    _commitHeard();
    if (_items.isEmpty) {
      await _cancelListening();
      return;
    }
    _finished = true;
    await _speech.stop();
    await VoiceSound.end(success: true);
    if (mounted) {
      Navigator.pop(
        context,
        VoiceSearchResult.terms([
          for (final item in _items)
            if (!_leaving.contains(item)) item.text,
        ]),
      );
    }
  }

  static String _capitalise(String text) => text
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  Product? _matchFor(String phrase) {
    final q = phrase.toLowerCase().trim();
    if (q.isEmpty) return null;
    final tokens = q.split(RegExp(r'\s+'));
    final products = context.read<ProductProvider>().allProducts;
    Product? best;
    var bestScore = 0;
    for (final p in products) {
      if ((p.imageUrl ?? '').isEmpty) continue;
      final name = p.name.toLowerCase();
      final hay = '$name ${p.brand ?? ''} ${p.category}'.toLowerCase();
      var score = 0;
      if (name.contains(q)) {
        score = 3;
      } else if (tokens.every(hay.contains)) {
        score = 2;
      } else if (tokens.any((t) => t.length > 2 && name.contains(t))) {
        score = 1;
      }
      if (score > bestScore) {
        best = p;
        bestScore = score;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final screen = MediaQuery.of(context).size.height;
    final hasItems = _items.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _circleButton(
          size: 56,
          color: _ink,
          icon: Iconsax.close_circle_copy,
          iconColor: Colors.white,
          onTap: () => Navigator.pop(context),
        ),
        const SizedBox(height: 14),

        AnimatedSize(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: Container(
            height: hasItems ? null : screen * 0.74,
            constraints: BoxConstraints(maxHeight: screen * 0.74),
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              color: Colors.white,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: hasItems ? 0 : 1,
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOut,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeInOut,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _listening
                              ? const [
                                  Color(0xFFD6EFD4),
                                  Color(0xFFF1FAF0),
                                  Colors.white,
                                ]
                              : const [
                                  Color(0xFFCDEBCB),
                                  Color(0xFFF4FBF3),
                                  Colors.white,
                                ],
                        ),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 260,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _listening ? 1 : 0,
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOut,
                      child: AnimatedBuilder(
                        animation: _loop,
                        builder: (context, _) => CustomPaint(
                          painter: _ListeningGlowPainter(
                            phase: _loop.value,
                            level: _levels.last,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                TweenAnimationBuilder<double>(
                  key: ValueKey(hasItems),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOut,
                  builder: (context, t, child) =>
                      Opacity(opacity: t, child: child),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: hasItems
                          ? MainAxisSize.min
                          : MainAxisSize.max,
                      children: [
                        if (hasItems) ...[
                          Flexible(child: _buildList()),
                          _buildShowProducts(),
                        ] else ...[
                          const SizedBox(height: 56),
                          Text(
                            l10n.voiceTitle,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 28,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                          Expanded(
                            child: _listening && _heard.isNotEmpty
                                ? _buildHeard()
                                : _buildTips(),
                          ),
                        ],
                        if (_problem != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(32, 0, 32, 12),
                            child: Text(
                              _problem!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: const Color(0xFFB3261E),
                              ),
                            ),
                          ),
                        _listening ? _buildListeningBar() : _buildActions(),
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.voiceShoppingList,
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
              Pressable(
                child: GestureDetector(
                  onTap: _clearAll,
                  child: Text(
                    l10n.voiceClearAll,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.primaryColor,
                      decoration: TextDecoration.underline,
                      decorationStyle: TextDecorationStyle.dotted,
                      decorationColor: AppConstants.primaryColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (var i = 0; i < _items.length; i++) _buildRow(i),
                if (_listening && _heard.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      '$_heard…',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontStyle: FontStyle.italic,
                        color: Colors.black45,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(int index) {
    final item = _items[index];
    final image = item.match?.imageUrl;
    final leaving = _leaving.contains(item);

    return TweenAnimationBuilder<double>(
      key: ObjectKey(item),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset((1 - t) * 40, 0),
          child: child,
        ),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: leaving ? 0 : 1),
        duration: _leaveDuration,
        curve: Curves.easeInOutCubic,
        builder: (context, shown, child) => ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: shown,
            child: Opacity(opacity: shown, child: child),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (index > 0)
              Divider(height: 1, color: Colors.black.withValues(alpha: 0.08)),
            _rowBody(index, item, image),
          ],
        ),
      ),
    );
  }

  Widget _rowBody(int index, _ListItem item, String? image) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F5F7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: (image != null && image.isNotEmpty)
                ? AppNetworkImage(
                    image,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => _placeholderThumb(),
                  )
                : _placeholderThumb(),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 19,
                    fontWeight: FontWeight.w500,
                    color: _ink,
                  ),
                ),
                if (item.match == null)
                  Text(
                    l10n.voiceNoMatch,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: Colors.black45,
                    ),
                  ),
              ],
            ),
          ),
          if (item.match != null) const SizedBox(width: 8),
          Pressable(
            child: GestureDetector(
              onTap: () => _remove(item),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Iconsax.trash_copy,
                  color: Colors.black38,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholderThumb() =>
      const Icon(Iconsax.shopping_bag_copy, color: Colors.black26, size: 24);

  Widget _buildShowProducts() {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
      child: Pressable(
        child: GestureDetector(
          onTap: _showProducts,
          child: Container(
            height: 48,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppConstants.primaryColor,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: AppConstants.primaryColor.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Text(
              l10n.voiceShowProducts,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTips() {
    final l10n = AppLocalizations.of(context);
    final tips = _tips(l10n);

    const offsets = [
      EdgeInsets.only(left: 28, right: 90),
      EdgeInsets.only(left: 70, right: 28),
      EdgeInsets.only(left: 48, right: 100),
      EdgeInsets.only(left: 90, right: 24),
    ];
    return Center(
      child: AnimatedBuilder(
        animation: Listenable.merge([_enter, _loop]),
        builder: (context, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < tips.length; i++)
                () {
                  final start = i * 0.17;
                  final t = Interval(
                    start,
                    start + 0.45,
                    curve: Curves.easeOutBack,
                  ).transform(_enter.value);
                  final float = math.sin(2 * math.pi * _loop.value + i * 1.4);
                  return Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, (1 - t) * 28 + float * 3.5),
                      child: Transform.scale(
                        scale: 0.9 + 0.1 * t.clamp(0.0, 1.0),
                        child: Padding(
                          padding: offsets[i].add(
                            const EdgeInsets.only(bottom: 14),
                          ),
                          child: Align(
                            alignment: i.isEven
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: _bubble(tips[i].$1, tips[i].$2),
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          );
        },
      ),
    );
  }

  Widget _bubble(String emoji, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF3B3B3B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeard() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          _heard,
          textAlign: TextAlign.center,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 24,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
      ),
    );
  }

  Widget _buildActions() {
    final l10n = AppLocalizations.of(context);
    if (_pickingPhoto) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _labelled(
            l10n.voiceCamera,
            _circleButton(
              size: 78,
              color: Colors.white,
              icon: Iconsax.camera_copy,
              iconColor: _ink,
              border: true,
              onTap: () => Navigator.pop(
                context,
                const VoiceSearchResult.photo(ImageSource.camera),
              ),
            ),
          ),
          const SizedBox(width: 36),
          _labelled(
            l10n.voiceGallery,
            _circleButton(
              size: 78,
              color: Colors.white,
              icon: Iconsax.gallery_copy,
              iconColor: _ink,
              border: true,
              onTap: () => Navigator.pop(
                context,
                const VoiceSearchResult.photo(ImageSource.gallery),
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _labelled(
          l10n.voiceUpload,
          _circleButton(
            size: 78,
            color: Colors.white,
            icon: Iconsax.camera_copy,
            iconColor: _ink,
            border: true,
            onTap: () => setState(() => _pickingPhoto = true),
          ),
        ),
        const SizedBox(width: 36),
        _labelled(
          l10n.voiceSpeak,
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                for (final phase in const [0.0, 0.5])
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _loop,
                      builder: (context, _) {
                        final v = (_loop.value + phase) % 1.0;
                        return Container(
                          width: 78 * (1 + 0.55 * v),
                          height: 78 * (1 + 0.55 * v),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppConstants.primaryColor.withValues(
                              alpha: 0.16 * (1 - v),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                _circleButton(
                  size: 78,
                  color: _ink,
                  icon: Iconsax.microphone_2_copy,
                  iconColor: Colors.white,
                  onTap: _start,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildListeningBar() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.voiceListening,
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF4A4F63),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: 300,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              _circleButton(
                size: 62,
                color: const Color(0xFFF1F1F4),
                icon: Iconsax.close_circle_copy,
                iconColor: _ink,
                onTap: _cancelListening,
              ),
              Expanded(child: _buildWave()),
              _circleButton(
                size: 62,
                color: AppConstants.primaryColor,
                icon: Iconsax.tick_circle_copy,
                iconColor: Colors.white,
                onTap: _showProducts,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWave() {
    return SizedBox(
      height: 46,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final level in _levels)
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 3,
              height: 5 + 38 * level,
              margin: const EdgeInsets.symmetric(horizontal: 1.2),
              decoration: BoxDecoration(
                color: AppConstants.primaryColor.withValues(
                  alpha: 0.35 + 0.65 * level,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }

  Widget _labelled(String label, Widget button) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF4A4F63),
          ),
        ),
        const SizedBox(height: 10),
        button,
      ],
    );
  }

  Widget _circleButton({
    required double size,
    required Color color,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
    bool border = false,
  }) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: color,
            border: border
                ? Border.all(
                    color: Colors.black.withValues(alpha: 0.08),
                    width: 1.5,
                  )
                : null,
            boxShadow: border
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Icon(icon, color: iconColor, size: size * 0.4),
        ),
      ),
    );
  }
}

class _ListeningGlowPainter extends CustomPainter {
  final double phase;
  final double level;

  const _ListeningGlowPainter({required this.phase, required this.level});

  static const _pools = [
    (Color(0xFF0E9F18), 1.0, 0.0, 0.62),
    (Color(0xFF7CCB60), -1.0, 0.33, 0.52),
    (Color(0xFFFFB300), 2.0, 0.66, 0.46),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final swell = 0.85 + 0.35 * level.clamp(0.0, 1.0);
    for (final (color, speed, offset, radius) in _pools) {
      final t = 2 * math.pi * (phase * speed + offset);
      final center = Offset(
        size.width * (0.5 + 0.38 * math.sin(t)),
        size.height * (1.0 - 0.08 * math.cos(t)),
      );
      final r = size.width * radius * swell;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.42 + 0.25 * level.clamp(0.0, 1.0)),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r));
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(_ListeningGlowPainter old) =>
      old.phase != phase || old.level != level;
}
