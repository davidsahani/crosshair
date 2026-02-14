import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:settings/utils/nt_utils.dart';

void main() {
  test('NtUtils suspend and resume process', () async {
    // Start a dummy process (notepad.exe)
    final process = await Process.start('notepad.exe', []);
    final pid = process.pid;

    print('Started notepad.exe with PID: $pid');

    try {
      // Give it a moment to start and initialize threads
      await Future.delayed(const Duration(seconds: 1));

      // Initial state: Should not be suspended
      bool isSuspended = NtUtils.isProcessSuspended(pid);
      print('Initial suspended state: $isSuspended');
      expect(
        isSuspended,
        isFalse,
        reason: 'Process should not be suspended initially',
      );

      // Suspend
      print('Suspending process...');
      final suspendResult = NtUtils.suspendProcess(pid);
      expect(
        suspendResult,
        isTrue,
        reason: 'suspendProcess should return true',
      );

      // Wait for suspension to take effect
      await Future.delayed(const Duration(milliseconds: 500));

      // Check state
      isSuspended = NtUtils.isProcessSuspended(pid);
      print('Suspended state after suspend: $isSuspended');
      expect(
        isSuspended,
        isTrue,
        reason: 'Process should be suspended after suspendProcess',
      );

      // Resume
      print('Resuming process...');
      final resumeResult = NtUtils.resumeProcess(pid);
      expect(resumeResult, isTrue, reason: 'resumeProcess should return true');

      // Check state
      isSuspended = NtUtils.isProcessSuspended(pid);
      print('Suspended state after resume: $isSuspended');
      expect(
        isSuspended,
        isFalse,
        reason: 'Process should not be suspended after resumeProcess',
      );
    } finally {
      // Cleanup
      print('Killing process $pid');
      process.kill();
    }
  });
}
