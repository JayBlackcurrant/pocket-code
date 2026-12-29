import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extension/context.dart';
import '../providers/diff_providers.dart';
import 'code_view.dart';

/// Full-file code viewer for a task worktree (S2-08).
@RoutePage()
class CodeViewerPage extends ConsumerWidget {
  const CodeViewerPage({required this.taskId, required this.path, super.key});

  final String taskId;
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(fileContentProvider(taskId, path));
    return Scaffold(
      appBar: AppBar(title: Text(path.split('/').last)),
      body: file.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: Text('$e', style: context.text.regular14),
        ),
        data: (f) => CodeView(
          path: path,
          content: f.content,
          binary: f.binary,
          truncated: f.truncated,
        ),
      ),
    );
  }
}
