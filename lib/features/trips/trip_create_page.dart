import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../core/models.dart';
import '../../shared/currency_picker.dart';

class TripCreatePage extends ConsumerStatefulWidget {
  const TripCreatePage({super.key});
  @override
  ConsumerState<TripCreatePage> createState() => _TripCreatePageState();
}

class _TripCreatePageState extends ConsumerState<TripCreatePage> {
  final _title = TextEditingController();
  String? _currency;
  bool _saving = false;
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final base = ref.read(defaultCurrencyProvider);
      final id = await ref
          .read(tripRepositoryProvider)
          .create(
            Trip(
              title: _title.text.trim(),
              baseCurrency: base,
              entryCurrency: _currency ?? base,
            ),
          );
      if (!mounted) return;
      ref.invalidate(tripsProvider);
      ref.invalidate(tripTotalsProvider);
      await rememberActiveTrip(ref, id);
      if (mounted) context.pushReplacement('/trip/$id');
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('创建失败，请重试')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = ref.watch(defaultCurrencyProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('新建旅行')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('下一站，去哪里？', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(
            '从一个名字开始，花费慢慢记。',
            style: TextStyle(color: appColors(context).ink3),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _title,
            autofocus: true,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: '旅行名称',
              hintText: '如：关西，慢慢走',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('常用消费币种'),
            subtitle: Text(currencyLabel(_currency ?? base)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final code = await showCurrencyPicker(context, title: '常用消费币种');
              if (code != null && mounted) setState(() => _currency = code);
            },
          ),
          Text(
            '统计本币 ${currencyLabel(base)}',
            style: TextStyle(fontSize: 12, color: appColors(context).ink3),
          ),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: _saving || _title.text.trim().isEmpty ? null : _save,
            child: Text(_saving ? '正在创建…' : '创建旅行'),
          ),
        ],
      ),
    );
  }
}
