import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../components/components.dart';

/// Clean Soft Ivory arithmetic calculator screen.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _display = '0';
  String _expression = '';
  double? _pending;
  String? _op;
  bool _resetNext = false;

  void _onTap(String key) {
    setState(() {
      if (key == 'C') {
        _display = '0';
        _expression = '';
        _pending = null;
        _op = null;
        _resetNext = false;
        return;
      }

      if (key == '⌫') {
        if (_resetNext) return;
        _display =
            _display.length > 1 ? _display.substring(0, _display.length - 1) : '0';
        return;
      }

      if (key == '%') {
        final v = double.tryParse(_display) ?? 0;
        _display = _format(v / 100);
        return;
      }

      if (const ['+', '-', '×', '÷'].contains(key)) {
        _pending = double.tryParse(_display) ?? 0;
        _op = key;
        _expression = '${_format(_pending!)} $key';
        _resetNext = true;
        return;
      }

      if (key == '=') {
        if (_pending == null || _op == null) return;
        final current = double.tryParse(_display) ?? 0;
        var res = current;
        switch (_op) {
          case '+':
            res = _pending! + current;
          case '-':
            res = _pending! - current;
          case '×':
            res = _pending! * current;
          case '÷':
            res = current == 0 ? 0 : _pending! / current;
        }
        _expression = '${_format(_pending!)} $_op ${_format(current)} =';
        _display = _format(res);
        _pending = null;
        _op = null;
        _resetNext = true;
        return;
      }

      if (key == '.' && _display.contains('.') && !_resetNext) {
        return;
      }

      if (_resetNext || (_display == '0' && key != '.')) {
        _display = key == '.' ? '0.' : key;
        _resetNext = false;
      } else {
        _display += key;
      }
    });
  }

  String _format(double value) {
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['C', '⌫', '%', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '+'],
    ];

    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const AppHeader(
            title: 'Calculator',
            subtitle: 'Productivity',
            showBackButton: true,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warmCream,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _expression,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            _display,
                            style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...rows.map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: row.map((key) {
                          final isOp =
                              const ['+', '-', '×', '÷', '%'].contains(key);
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: SecondaryButton(
                                label: key,
                                useTerracotta: isOp || key == 'C',
                                onPressed: () => _onTap(key),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SecondaryButton(
                            label: '0',
                            onPressed: () => _onTap('0'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SecondaryButton(
                            label: '.',
                            onPressed: () => _onTap('.'),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: PrimaryButton(
                            label: '=',
                            onPressed: () => _onTap('='),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
