import 'dart:ui';

import 'package:flutter/material.dart';

class BangladeshMapLoader extends StatefulWidget {
  const BangladeshMapLoader({
    super.key,
    this.isBn = false,
    this.showLogo = true,
    this.showLabel = true,
    this.mapWidth = 175,
    this.repeat = false,
  });

  final bool isBn;
  final bool showLogo;
  final bool showLabel;
  final double mapWidth;
  final bool repeat;

  @override
  State<BangladeshMapLoader> createState() => _BangladeshMapLoaderState();
}

class _BangladeshMapLoaderState extends State<BangladeshMapLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static final Path _outlinePath = _parseSimpleSvgPath(_mapOutlineSvg);
  static final Path _divisionsPath = _parseSimpleSvgPath(_divisionBordersSvg);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.repeat) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mapHeight = widget.mapWidth * (640.0 / 465.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showLogo) ...[
          Image.asset(
            'assets/images/logo.png',
            height: 44,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: widget.mapWidth,
          height: mapHeight,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _BangladeshMapPainter(
                  progress: Curves.easeInOutCubic.transform(_controller.value),
                  outlinePath: _outlinePath,
                  divisionsPath: _divisionsPath,
                ),
              );
            },
          ),
        ),
        if (widget.showLabel) ...[
          const SizedBox(height: 18),
          Text(
            widget.isBn
                ? 'বন্যা তথ্য প্রস্তুত হচ্ছে'
                : 'PREPARING FLOOD INTELLIGENCE',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF12241C),
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          _PulsingDots(animation: _controller),
        ],
      ],
    );
  }
}

class BangladeshMapLoadingOverlay extends StatefulWidget {
  const BangladeshMapLoadingOverlay({
    super.key,
    required this.isBn,
    this.duration = const Duration(milliseconds: 2400),
  });

  final bool isBn;
  final Duration duration;

  @override
  State<BangladeshMapLoadingOverlay> createState() =>
      _BangladeshMapLoadingOverlayState();
}

class _BangladeshMapLoadingOverlayState
    extends State<BangladeshMapLoadingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exitController;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _exitController = AnimationController(
      vsync: this,
      duration: widget.duration + const Duration(milliseconds: 420),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _dismissed = true);
        }
      });
    _exitController.forward();
  }

  @override
  void dispose() {
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _exitController,
        builder: (context, child) {
          final totalMs =
              widget.duration.inMilliseconds + 420;
          final fadeStart = widget.duration.inMilliseconds / totalMs;
          final opacity = _exitController.value <= fadeStart
              ? 1.0
              : (1.0 -
                      (_exitController.value - fadeStart) /
                          (1.0 - fadeStart))
                  .clamp(0.0, 1.0);
          return Opacity(opacity: opacity, child: child);
        },
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
          child: Container(
            color: const Color(0xE8F4F0E6),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(24),
            child: BangladeshMapLoader(isBn: widget.isBn),
          ),
        ),
      ),
    );
  }
}

class _PulsingDots extends StatelessWidget {
  const _PulsingDots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = ((animation.value * 2.5) - (i * 0.22)) % 1.0;
            final alpha = (0.3 + 0.7 * (1.0 - (phase - 0.5).abs() * 2.0))
                .clamp(0.25, 1.0);
            return Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3.5),
              decoration: BoxDecoration(
                color: const Color(0xFF12241C).withValues(alpha: alpha),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}

class _BangladeshMapPainter extends CustomPainter {
  _BangladeshMapPainter({
    required this.progress,
    required this.outlinePath,
    required this.divisionsPath,
  });

  final double progress;
  final Path outlinePath;
  final Path divisionsPath;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 465.0;
    final scaleY = size.height / 640.0;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3.2 / scaleX
      ..color = const Color(0x2E11241C);

    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3.2 / scaleX
      ..color = const Color(0xFF11241C);

    final divTrackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.0 / scaleX
      ..color = const Color(0x2E11241C);

    final divProgressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.0 / scaleX
      ..color = const Color(0xFF11241C);

    canvas.drawPath(outlinePath, trackPaint);
    canvas.drawPath(divisionsPath, divTrackPaint);

    if (progress > 0) {
      _drawPartialPath(canvas, outlinePath, progress, progressPaint);
      final divProgress = ((progress - 0.08) / 0.92).clamp(0.0, 1.0);
      if (divProgress > 0) {
        _drawPartialPath(canvas, divisionsPath, divProgress, divProgressPaint);
      }
    }

    canvas.restore();
  }

  void _drawPartialPath(Canvas canvas, Path path, double t, Paint paint) {
    for (final metric in path.computeMetrics()) {
      final len = metric.length * t;
      if (len > 0) {
        canvas.drawPath(metric.extractPath(0, len), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BangladeshMapPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

Path _parseSimpleSvgPath(String d) {
  final path = Path();
  final tokens = d
      .trim()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  int i = 0;
  while (i < tokens.length) {
    final cmd = tokens[i++];
    if (cmd == 'M' && i + 1 < tokens.length) {
      final x = double.parse(tokens[i++]);
      final y = double.parse(tokens[i++]);
      path.moveTo(x, y);
    } else if (cmd == 'L' && i + 1 < tokens.length) {
      final x = double.parse(tokens[i++]);
      final y = double.parse(tokens[i++]);
      path.lineTo(x, y);
    } else if (cmd == 'Z') {
      path.close();
    }
  }
  return path;
}

const String _mapOutlineSvg =
    'M 38 0 L 41 1 L 43 10 L 48 10 L 55 19 L 61 18 L 61 22 L 67 25 L 69 32 L 73 32 L 72 36 L 67 36 L 68 38 L 79 36 L 80 42 L 84 43 L 85 39 L 90 38 L 90 33 L 97 37 L 97 33 L 93 34 L 93 31 L 89 30 L 90 23 L 93 23 L 93 20 L 96 20 L 97 24 L 101 26 L 106 26 L 108 35 L 112 36 L 109 38 L 110 43 L 111 40 L 115 41 L 115 45 L 111 43 L 113 55 L 121 57 L 125 60 L 124 63 L 132 69 L 136 70 L 138 66 L 141 66 L 141 70 L 147 71 L 150 69 L 152 70 L 152 74 L 155 74 L 158 63 L 161 64 L 161 60 L 157 61 L 157 59 L 159 59 L 159 57 L 156 56 L 156 54 L 159 53 L 157 49 L 161 50 L 161 46 L 166 45 L 167 53 L 173 53 L 175 56 L 174 58 L 178 60 L 177 66 L 180 66 L 180 71 L 183 70 L 185 72 L 182 76 L 186 76 L 185 81 L 182 83 L 182 88 L 180 89 L 182 101 L 187 109 L 184 129 L 181 134 L 181 144 L 184 149 L 187 147 L 195 147 L 197 150 L 202 150 L 207 155 L 214 155 L 221 159 L 231 159 L 240 164 L 262 160 L 265 162 L 277 160 L 283 163 L 294 162 L 300 159 L 326 158 L 326 160 L 338 161 L 345 165 L 358 162 L 359 166 L 362 167 L 365 164 L 371 164 L 371 162 L 404 160 L 422 171 L 427 171 L 435 176 L 439 176 L 440 184 L 443 183 L 443 187 L 447 188 L 446 196 L 442 195 L 441 197 L 435 197 L 427 191 L 421 191 L 422 198 L 426 200 L 424 213 L 420 214 L 421 235 L 418 236 L 413 233 L 414 244 L 411 244 L 408 250 L 400 250 L 397 248 L 395 249 L 397 255 L 393 252 L 390 253 L 392 263 L 387 276 L 382 271 L 381 267 L 373 265 L 373 275 L 366 273 L 364 266 L 362 266 L 363 272 L 357 282 L 345 281 L 336 277 L 336 292 L 328 291 L 328 293 L 325 294 L 325 298 L 319 302 L 319 304 L 323 306 L 320 316 L 314 318 L 314 322 L 318 324 L 317 328 L 314 327 L 314 331 L 318 336 L 318 342 L 322 345 L 326 358 L 329 358 L 327 364 L 333 389 L 336 393 L 338 392 L 334 380 L 334 373 L 340 370 L 347 378 L 353 400 L 358 401 L 358 403 L 362 400 L 371 398 L 375 395 L 375 391 L 379 390 L 377 379 L 374 374 L 374 366 L 382 353 L 389 351 L 393 345 L 393 336 L 390 328 L 391 320 L 394 319 L 401 328 L 404 328 L 412 318 L 418 321 L 418 327 L 422 320 L 427 323 L 425 333 L 428 335 L 429 349 L 432 353 L 432 358 L 435 359 L 434 363 L 436 365 L 436 369 L 433 372 L 433 387 L 436 390 L 435 405 L 443 413 L 444 425 L 449 428 L 451 438 L 450 448 L 452 450 L 452 462 L 455 467 L 455 478 L 458 488 L 458 491 L 454 493 L 456 495 L 458 512 L 461 517 L 459 521 L 460 525 L 458 526 L 457 546 L 461 569 L 465 580 L 464 584 L 456 588 L 453 573 L 449 573 L 448 576 L 441 575 L 436 563 L 432 563 L 429 569 L 425 568 L 424 574 L 418 577 L 419 590 L 415 595 L 418 596 L 417 600 L 420 600 L 420 603 L 424 605 L 424 619 L 430 629 L 431 640 L 428 640 L 426 637 L 416 612 L 401 594 L 400 575 L 391 565 L 392 562 L 397 560 L 397 550 L 394 559 L 389 559 L 387 563 L 384 562 L 386 545 L 382 540 L 388 525 L 388 517 L 384 508 L 383 497 L 378 493 L 376 482 L 372 478 L 370 460 L 366 451 L 356 439 L 346 433 L 340 425 L 328 426 L 322 430 L 325 435 L 325 441 L 321 451 L 314 459 L 310 459 L 301 446 L 283 435 L 277 429 L 273 417 L 269 413 L 263 412 L 262 406 L 264 400 L 261 391 L 261 374 L 257 377 L 255 384 L 248 388 L 248 393 L 251 397 L 254 388 L 259 388 L 259 396 L 257 398 L 255 396 L 252 397 L 257 403 L 257 407 L 245 411 L 243 420 L 249 431 L 249 442 L 258 450 L 261 457 L 258 461 L 261 462 L 259 475 L 262 473 L 262 477 L 259 478 L 258 476 L 255 481 L 260 480 L 262 483 L 266 465 L 265 449 L 261 445 L 253 442 L 255 436 L 253 425 L 257 420 L 261 420 L 266 434 L 272 440 L 273 449 L 282 458 L 283 464 L 281 467 L 281 482 L 278 495 L 267 506 L 260 506 L 257 510 L 255 519 L 252 520 L 248 517 L 248 513 L 255 506 L 255 503 L 259 505 L 259 486 L 257 486 L 257 500 L 252 504 L 250 510 L 248 510 L 246 505 L 247 513 L 243 517 L 232 524 L 229 523 L 229 517 L 233 510 L 232 502 L 234 498 L 231 501 L 223 524 L 217 529 L 212 529 L 206 525 L 207 521 L 201 522 L 200 520 L 201 512 L 204 510 L 206 504 L 199 510 L 196 502 L 197 513 L 194 514 L 191 512 L 191 507 L 188 502 L 189 493 L 186 486 L 187 495 L 182 500 L 184 502 L 186 519 L 183 519 L 182 523 L 176 525 L 172 521 L 172 524 L 168 525 L 164 523 L 162 517 L 161 521 L 167 527 L 168 532 L 162 533 L 158 530 L 156 531 L 158 537 L 154 537 L 151 533 L 151 523 L 154 524 L 152 522 L 154 501 L 152 506 L 149 506 L 149 501 L 146 503 L 150 515 L 146 517 L 144 522 L 146 526 L 144 532 L 137 537 L 134 534 L 133 527 L 130 528 L 130 524 L 127 526 L 126 522 L 128 542 L 119 544 L 120 534 L 117 530 L 117 523 L 116 528 L 112 529 L 105 515 L 107 504 L 103 500 L 103 495 L 106 489 L 104 488 L 102 480 L 99 479 L 99 472 L 96 470 L 95 462 L 97 461 L 97 455 L 92 446 L 93 440 L 91 440 L 91 435 L 93 430 L 90 428 L 90 422 L 94 420 L 94 413 L 89 412 L 88 406 L 87 404 L 84 405 L 83 399 L 83 397 L 86 397 L 85 388 L 96 376 L 82 374 L 81 372 L 77 375 L 75 372 L 70 371 L 68 365 L 72 364 L 72 360 L 74 359 L 73 354 L 74 351 L 77 350 L 78 345 L 76 344 L 72 347 L 64 339 L 62 333 L 58 334 L 55 330 L 55 313 L 58 311 L 56 304 L 66 303 L 68 299 L 72 299 L 71 292 L 74 291 L 71 290 L 71 279 L 68 279 L 68 277 L 73 274 L 71 269 L 71 258 L 69 256 L 61 257 L 57 255 L 53 257 L 51 253 L 43 249 L 31 249 L 25 242 L 18 240 L 16 236 L 12 235 L 0 218 L 0 214 L 5 210 L 6 203 L 15 196 L 12 187 L 22 185 L 25 188 L 25 193 L 32 194 L 32 187 L 38 186 L 39 180 L 43 178 L 42 167 L 44 166 L 44 162 L 42 157 L 50 157 L 55 160 L 70 157 L 72 160 L 76 159 L 78 161 L 83 157 L 91 161 L 92 157 L 94 157 L 93 153 L 98 151 L 98 148 L 90 147 L 89 144 L 86 145 L 84 143 L 80 136 L 81 127 L 79 127 L 79 124 L 75 124 L 75 127 L 71 126 L 69 129 L 64 129 L 60 125 L 53 125 L 51 121 L 48 120 L 48 117 L 43 114 L 44 108 L 38 106 L 35 101 L 28 98 L 25 92 L 12 94 L 9 91 L 7 78 L 10 76 L 12 69 L 16 67 L 16 62 L 14 61 L 15 54 L 22 49 L 30 48 L 34 44 L 33 38 L 39 35 L 39 32 L 42 32 L 43 29 L 46 31 L 50 29 L 46 20 L 41 20 L 38 17 L 35 18 L 35 20 L 32 19 L 32 13 L 38 0 Z';

const String _divisionBordersSvg =
    'M 159.5 175.3 L 158.3 174.3 L 151.8 175.2 L 151 177.8 L 149.2 177.8 L 147.9 176 L 143.2 175.2 L 140.3 171.9 L 139.1 174.1 L 136.1 172.3 L 135 174 L 131.8 173.6 L 130.9 169.7 L 128 168.7 L 124.2 167.9 L 122.4 169.2 L 122.1 169.5 L 119.9 167.9 L 120.6 167 L 117.3 162.7 L 115.5 161.6 L 114.1 158.7 L 115.3 155 L 111.6 153.9 L 105.9 154.5 L 103.9 151.5 L 100.2 152.6 L 96.4 149.7 L 96.4 149.7 L 96.4 149.7 L 96.4 149.7 M 248.5 406.7 L 248.9 399.2 L 247.2 393.9 L 243.4 390.3 L 246.4 389.5 L 244.3 385.9 L 247.2 383.7 L 250.2 379.3 L 248.5 374 L 246.4 365.1 L 245.5 358.5 L 246.8 353.6 L 251.5 346.1 L 260.4 342.6 L 258.2 333.3 L 257.8 324.9 L 260.8 325.3 L 263.3 322.2 L 263.8 317.8 L 268.4 311.2 L 268 307.2 L 271.4 304.1 L 275.6 306.3 L 282.4 305 L 284.9 301 L 287.5 293.9 L 290 293.9 L 287.9 290.4 L 291.3 285.5 L 295.5 284.6 L 295.5 282.4 L 297.2 280.7 L 297.2 277.1 L 294.7 276.2 L 291.7 272.3 L 296.3 267.4 L 300.6 268.3 L 302.7 264.7 L 310.7 263.4 L 311.2 263.4 M 187.1 418.2 L 188 414.5 L 194 415.1 L 196.4 412 L 196.1 408.5 L 199.6 404.8 L 200.2 401.3 L 203.8 400.4 L 204.1 398.2 L 207.4 398.2 L 207.1 394.1 L 212.2 393.8 L 214.3 391.6 L 215.8 392.6 L 214.9 401.7 L 220.3 403.8 L 225.4 402.3 L 227.5 404.8 L 229 400.7 L 234.4 398.5 L 238.6 399.8 L 242.8 402.3 L 247.5 406.3 L 252.9 408.5 L 258 411 L 260.4 413.5 L 262.5 418.5 L 265.8 425.4 L 267.3 432.6 L 270 442 L 273.3 446.7 L 277.8 452 L 282 457.9 L 281.4 462.9 L 288 469.8 L 291.5 474.2 L 291.5 478.6 L 288.6 483.6 L 288.3 488.6 L 288.3 500.2 L 289.2 506.7 L 289.2 506.7 M 128.1 301.9 L 128.7 311.9 L 129.3 313.8 L 125.1 316.9 L 126.3 320 L 132.5 326.2 L 137.2 324.4 L 138.9 326.7 L 142.7 330.6 L 144.4 338.2 L 148.2 342.1 L 146.5 342.6 L 144.8 343.5 L 144.8 345.7 L 150.3 345.7 L 154.5 349.2 L 155 353.6 L 158.3 359.4 L 155.4 357.6 L 153.7 359.4 L 155.8 361.6 L 155 366.5 L 156.2 370.4 L 160 370.4 L 157.1 372.7 L 157.9 376.2 L 161.7 375.3 L 164.3 377.5 L 163.8 381.9 L 167.2 379.7 L 170.6 381.1 L 167.2 389 L 163.8 389 L 168.5 394.3 L 170.6 399.2 L 175.7 401.8 L 174 407.2 L 177.8 409.4 L 176.1 412 L 177 415.6 L 179.5 417.8 L 184.2 415.6 L 187.1 418.2 L 187.5 427.5 L 181.6 428.8 L 181.6 433.7 L 185.4 433.7 L 188.8 435.5 L 188.4 440.3 L 190.5 446.5 L 188.8 449.6 L 190.5 457.6 L 185.4 452.7 L 182.5 450.9 L 183.7 454.9 L 187.5 458.9 L 189.2 460.7 L 187.1 460.7 L 184.2 464.2 L 184.2 469.5 L 180.4 477 L 178.7 484.5 L 181.6 489 L 182.9 496.5 L 179.5 502.7 L 181.6 507.5 L 179.9 514.6 L 182.5 519 L 182 522.1 L 182.9 531.4 L 182.9 531.9 M 176.1 136.5 L 171.9 132.9 L 171 135.6 L 173.2 137.4 L 169.3 139.1 L 169.3 146.2 L 171.9 149.7 L 172.3 152.8 L 170.2 156.4 L 167.7 155.9 L 165.1 158.1 L 164.7 162.1 L 160 169.2 L 161.3 172.7 L 159.6 175.4 L 161.7 177.6 L 159.6 179.4 L 161.7 179.8 L 161.7 182 L 160 184.2 L 161.7 186 L 162.2 188.2 L 163.8 192.6 L 162.2 193.1 L 162.2 197.5 L 164.3 200.6 L 168.1 200.2 L 168.1 202.8 L 167.2 204.1 L 168.5 206.4 L 169.3 204.6 L 174.4 207.7 L 174 209.9 L 171.9 210.3 L 174 213.9 L 173.6 219.2 L 173.2 222.7 L 171 222.3 L 172.7 225.8 L 171.9 228.5 L 171 230.2 L 169.3 230.2 L 167.2 231.6 L 168.9 235.1 L 168.9 239.1 L 165.5 243.1 L 169.8 246.6 L 170.6 248.8 L 168.5 250.6 L 173.2 257.2 L 173.2 262.5 L 172.3 267.8 L 173.6 270.9 L 171.9 272.3 L 175.3 274.9 L 176.1 279.3 L 176.1 283.8 L 173.6 287.7 L 166 289.5 L 162.6 289.1 L 161.3 292.6 L 160 297 L 163.4 299.2 L 165.1 298.4 L 167.2 302.3 L 165.5 302.8 L 162.6 300.1 L 162.6 303.2 L 168.1 305 L 171.5 307.2 L 166 309.4 L 161.7 309 L 156.2 306.8 L 148.6 309.9 L 139.3 304.5 L 137.6 300.1 L 132.5 293.9 L 133.4 299.2 L 131.2 301 L 131.2 301.5 L 126.6 301 L 125.3 298.8 L 120.2 291.7 L 113.9 292.2 L 111.8 290 L 105.8 290.4 L 102.5 292.2 L 102.5 291.7 L 101.2 289.5 L 99.1 289.5 L 97.4 286.4 L 98.2 281.5 L 95.7 278.5 L 91 278.5 L 88.1 275.8 L 86.4 278.5 L 82.1 277.6 L 77.5 278 L 69.4 271.4 L 65.6 270.9 L 65.6 270.9 M 290 161.2 L 290 169.6 L 292.5 171.4 L 288.7 171.4 L 287.5 173.2 L 291.3 174.5 L 289.6 176.3 L 288.7 180.7 L 290.8 183.8 L 290.4 188.7 L 296.3 190 L 298 193.5 L 304 194.4 L 306.9 197.5 L 306.5 200.2 L 307.8 203.3 L 310.7 199.7 L 313.3 202.4 L 313.3 205 L 310.3 205.9 L 309 210.3 L 314.1 212.5 L 317.9 213.9 L 319.2 217.4 L 314.6 221.4 L 314.6 226.7 L 317.5 229.8 L 315.4 235.1 L 310.3 237.8 L 311.6 239.1 L 315 237.8 L 317.1 239.5 L 317.5 242.2 L 315.8 243.9 L 318.8 249.3 L 318.8 250.6 L 315.8 251 L 317.5 253.2 L 317.5 255.9 L 315 257.2 L 310.7 256.3 L 309.5 258.5 L 312 259.9 L 312.4 261.6 L 309.9 263.9 L 314.1 264.3 L 318.4 266.5 L 321.8 262.5 L 326.4 261.6 L 326 264.7 L 321.8 267.4 L 324.7 270.5 L 324.3 272.3 L 320.5 270.9 L 319.6 274.9 L 323 277.1 L 319.6 278 L 320.5 281.5 L 321.3 284.2 L 323.9 286 L 322.2 289.1 L 322.6 291.3 L 322.6 291.3 L 322.6 291.3 L 322.6 291.7';
