import 'package:flutter/material.dart';

/// 骨架屏：视图首次加载时占位（避免空白闪烁）。
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, this.rows = 6, this.compact = false});

  final int rows;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Color base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return IgnorePointer(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (int i = 0; i < rows; i++)
              Padding(
                padding: EdgeInsets.only(bottom: compact ? 10 : 16),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 4,
                      height: compact ? 28 : 44,
                      decoration: BoxDecoration(
                        color: base,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          FractionallySizedBox(
                            widthFactor: i.isEven ? 0.7 : 0.5,
                            child: _Bar(height: compact ? 12 : 14, color: base),
                          ),
                          const SizedBox(height: 6),
                          FractionallySizedBox(
                            widthFactor: 0.35,
                            child: _Bar(height: 10, color: base),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}
