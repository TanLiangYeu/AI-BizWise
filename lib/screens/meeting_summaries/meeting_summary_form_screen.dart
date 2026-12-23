import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../app/theme.dart';
import '../../models/ai_meeting_summary_model.dart';
import '../../models/meeting_media_file.dart';
import '../../models/meeting_summary_model.dart';
import '../../services/gemini_service.dart';
import '../../services/meeting_summary_service.dart';
import '../../services/speech_transcription_service.dart';
import '../../utils/meeting_summary_error_messages.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_feedback.dart';
import 'meeting_summary_content_widget.dart';

class MeetingSummaryFormScreen extends StatefulWidget {
  const MeetingSummaryFormScreen({super.key, this.meeting});

  final MeetingSummary? meeting;

  @override
  State<MeetingSummaryFormScreen> createState() =>
      _MeetingSummaryFormScreenState();
}

class _MeetingSummaryFormScreenState extends State<MeetingSummaryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _geminiService = GeminiService();
  final _meetingSummaryService = MeetingSummaryService();
  final _speechService = SpeechTranscriptionService();

  PlatformFile? _selectedMedia;
  MeetingMediaFile? _selectedMediaType;
  int? _selectedMediaSize;
  String? _transcriptSourceName;
  late DateTime? _meetingDate;
  late AiMeetingSummary? _generatedSummary;
  late MeetingSummaryInputMethod _inputMethod;
  Timer? _recordingTimer;
  Timer? _speechResultTimeout;
  DateTime? _recordingStartedAt;
  String _notesBeforeDictation = '';
  Duration _recordingDuration = Duration.zero;
  bool _isGenerating = false;
  bool _isTranscribingMedia = false;
  bool _isSaving = false;
  bool _isStartingSpeech = false;
  bool _isRecordingSpeech = false;
  bool _speechSessionActive = false;
  bool _receivedSpeech = false;
  bool _generatedNewSummary = false;

  bool get _isEditing => widget.meeting != null;
  bool get _notesChanged =>
      _isEditing &&
      _notesController.text.trim() != widget.meeting!.meetingNotes;

  @override
  void initState() {
    super.initState();
    final meeting = widget.meeting;
    _titleController.text = meeting?.title ?? '';
    _notesController.text = meeting?.meetingNotes ?? '';
    _meetingDate = meeting?.meetingDate ?? DateUtils.dateOnly(DateTime.now());
    _generatedSummary = meeting?.aiSummary;
    _inputMethod = meeting?.inputMethod ?? MeetingSummaryInputMethod.text;
    _notesController.addListener(_handleNotesChanged);
  }

  void _handleNotesChanged() {
    if (!_isEditing) return;
    final meeting = widget.meeting!;
    if (_notesController.text.trim() == meeting.meetingNotes) {
      if (!_generatedNewSummary && _generatedSummary == null) {
        setState(() => _generatedSummary = meeting.aiSummary);
      }
    } else if (_generatedSummary != null) {
      setState(() {
        _generatedSummary = null;
        _generatedNewSummary = false;
      });
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _speechResultTimeout?.cancel();
    unawaited(
      _speechService.cancel().catchError((Object error) {
        debugPrint('Speech recognition cleanup failed: $error');
      }),
    );
    _notesController
      ..removeListener(_handleNotesChanged)
      ..dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _startVoiceInput() async {
    if (_isStartingSpeech ||
        _isRecordingSpeech ||
        _speechSessionActive ||
        _isTranscribingMedia ||
        _isGenerating ||
        _isSaving) {
      return;
    }
    final continueWithDictation = await _confirmSpeechPermission();
    if (!continueWithDictation || !mounted) return;

    setState(() {
      _isStartingSpeech = true;
      _receivedSpeech = false;
      _recordingDuration = Duration.zero;
      _notesBeforeDictation = _notesController.text.trim();
    });
    _speechResultTimeout?.cancel();

    try {
      final availability = await _speechService.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
      );
      if (!mounted) return;
      if (availability != SpeechAvailability.ready) {
        setState(() => _isStartingSpeech = false);
        _showSpeechAvailabilityError(availability);
        return;
      }
      _speechSessionActive = true;
      await _speechService.startListening(onResult: _onSpeechResult);
      if (!mounted) return;
      setState(() {
        _isStartingSpeech = false;
        _isRecordingSpeech = _speechService.isListening;
      });
      if (_isRecordingSpeech) {
        _recordingStartedAt = DateTime.now();
        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          final startedAt = _recordingStartedAt;
          if (startedAt != null && mounted) {
            setState(
              () => _recordingDuration = DateTime.now().difference(startedAt),
            );
          }
        });
      } else {
        _speechSessionActive = false;
        _finishSpeechSession();
        _showSpeechError(SpeechTranscriptionFailure.unavailable);
      }
    } catch (error) {
      debugPrint('Speech recognition could not start: $error');
      if (mounted) {
        _speechSessionActive = false;
        setState(() {
          _isStartingSpeech = false;
          _isRecordingSpeech = false;
        });
        final permissionDenied =
            error is PlatformException &&
            '${error.code} ${error.message}'.toLowerCase().contains(
              'permission',
            );
        _showSpeechError(
          permissionDenied
              ? SpeechTranscriptionFailure.microphonePermissionDenied
              : SpeechTranscriptionFailure.unavailable,
        );
      }
    }
  }

  Future<void> _pickMeetingMedia() async {
    if (_isTranscribingMedia ||
        _isGenerating ||
        _isSaving ||
        _isRecordingSpeech ||
        _isStartingSpeech ||
        _speechSessionActive) {
      return;
    }

    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose a meeting audio file',
        type: FileType.custom,
        allowedExtensions: MeetingMediaFile.supportedExtensions,
      );
      if (file == null || !mounted) return;

      final mediaType = MeetingMediaFile.fromFileName(file.name);
      if (mediaType == null) {
        _showMessage(
          'Please select an audio file. Supported formats: MP3, M4A, WAV, AAC, and FLAC.',
        );
        return;
      }

      final fileSize = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (fileSize == null || fileSize <= 0) {
        _showMessage('The selected file is empty or could not be read.');
        return;
      }
      if (fileSize > MeetingMediaFile.maxBytes) {
        _showMessage('Audio file size must not exceed 10 MB.');
        return;
      }

      setState(() {
        _selectedMedia = file;
        _selectedMediaType = mediaType;
        _selectedMediaSize = fileSize;
      });
    } catch (error) {
      debugPrint('Meeting media selection failed: $error');
      if (mounted) {
        _showMessage(
          'Unable to open the selected meeting file. Please try again.',
          FeedbackKind.error,
        );
      }
    }
  }

  Future<void> _processMeetingMedia() async {
    final file = _selectedMedia;
    final mediaType = _selectedMediaType;
    if (file == null ||
        mediaType == null ||
        _isTranscribingMedia ||
        _isGenerating ||
        _isSaving ||
        _isStartingSpeech ||
        _isRecordingSpeech ||
        _speechSessionActive) {
      return;
    }
    setState(() => _isTranscribingMedia = true);
    try {
      if (_notesController.text.trim().isNotEmpty) {
        final replaceNotes = await _confirmReplaceMeetingNotes();
        if (!replaceNotes || !mounted) return;
      }

      final fileSize = file.lengthSync() ?? await file.length();
      if (fileSize == null || fileSize <= 0) {
        throw const FormatException('The selected file could not be read.');
      }
      if (fileSize > MeetingMediaFile.maxBytes) {
        throw const FormatException('Audio file size must not exceed 10 MB.');
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const FormatException('The selected file is empty.');
      }
      if (bytes.length > MeetingMediaFile.maxBytes) {
        throw const FormatException('Audio file size must not exceed 10 MB.');
      }

      final transcript = await _geminiService.transcribeMeetingMedia(
        mediaBytes: bytes,
        mimeType: mediaType.mimeType,
      );
      if (transcript.length > GeminiService.maxMeetingNotesLength) {
        throw const FormatException(
          'The transcript is too long to use. Choose a shorter meeting clip.',
        );
      }

      if (mounted) {
        _notesController.value = TextEditingValue(
          text: transcript,
          selection: TextSelection.collapsed(offset: transcript.length),
        );
        setState(() {
          _transcriptSourceName = file.name;
          _inputMethod = MeetingSummaryInputMethod.audio;
          _selectedMedia = null;
          _selectedMediaType = null;
          _selectedMediaSize = null;
        });
        _showMessage(
          'Transcript ready. Review and edit it before generating the summary.',
          FeedbackKind.success,
        );
      }
    } on FormatException catch (error) {
      if (mounted) _showMessage(error.message.toString());
    } catch (error) {
      if (mounted) {
        _showMessage(meetingSummaryErrorMessage(error), FeedbackKind.error);
      }
    } finally {
      if (mounted) setState(() => _isTranscribingMedia = false);
    }
  }

  Future<bool> _confirmReplaceMeetingNotes() async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Replace Current Meeting Notes?'),
            content: const Text(
              'Transcribing this file will replace the notes currently in the editor.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Replace and transcribe'),
              ),
            ],
          ),
        ) ??
        false;
  }

  String _formatFileSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  Future<void> _stopVoiceInput() async {
    if (!_isRecordingSpeech) return;
    _stopRecordingTimer();
    setState(() => _isRecordingSpeech = false);
    try {
      await _speechService.stopListening();
      if (mounted && _speechSessionActive) {
        _speechResultTimeout?.cancel();
        _speechResultTimeout = Timer(const Duration(seconds: 3), () {
          if (!mounted || !_speechSessionActive) return;
          _speechSessionActive = false;
          if (!_receivedSpeech) _showNoSpeechMessage();
        });
      }
    } catch (error) {
      debugPrint('Speech recognition could not stop: $error');
      if (mounted) {
        _showSpeechError(SpeechTranscriptionFailure.failed);
      }
    }
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    final recognizedWords = result.recognizedWords.trim();
    if (recognizedWords.isEmpty || !mounted) return;
    _receivedSpeech = true;

    final text = [
      if (_notesBeforeDictation.isNotEmpty) _notesBeforeDictation,
      recognizedWords,
    ].join('\n');
    _notesController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _inputMethod = MeetingSummaryInputMethod.voice;
    if (result.finalResult) {
      _speechResultTimeout?.cancel();
      _speechSessionActive = false;
      setState(() {});
    } else if (!_isRecordingSpeech) {
      _scheduleSpeechResultTimeout();
    }
  }

  void _onSpeechStatus(String status) {
    if (!mounted || status == SpeechToText.listeningStatus) return;
    _stopRecordingTimer();
    if (_isStartingSpeech || _isRecordingSpeech) {
      setState(() {
        _isStartingSpeech = false;
        _isRecordingSpeech = false;
      });
    }
    if (status == SpeechToText.doneStatus && _speechSessionActive) {
      setState(() => _speechSessionActive = false);
      _speechResultTimeout?.cancel();
      if (!_receivedSpeech) _showNoSpeechMessage();
    } else if (status == SpeechToText.notListeningStatus &&
        _speechSessionActive) {
      _scheduleSpeechResultTimeout();
    }
  }

  void _onSpeechError(SpeechTranscriptionFailure failure) {
    if (!mounted) return;
    _speechSessionActive = false;
    _speechResultTimeout?.cancel();
    _finishSpeechSession();
    _showSpeechError(failure);
  }

  void _finishSpeechSession() {
    _stopRecordingTimer();
    final shouldRebuild =
        _isStartingSpeech || _isRecordingSpeech || _speechSessionActive;
    _speechSessionActive = false;
    _speechResultTimeout?.cancel();
    if (shouldRebuild) {
      setState(() {
        _isStartingSpeech = false;
        _isRecordingSpeech = false;
      });
    }
  }

  void _stopRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _recordingStartedAt = null;
  }

  void _showSpeechAvailabilityError(SpeechAvailability availability) {
    final message = switch (availability) {
      SpeechAvailability.ready => '',
      SpeechAvailability.microphonePermissionDenied =>
        'Microphone permission is required to dictate notes. If permission was denied before, enable it in app settings. You can still type notes.',
      SpeechAvailability.recognitionUnavailable =>
        'Speech recognition is currently unavailable. You can enter meeting notes manually instead.',
    };
    if (message.isNotEmpty) _showMessage(message);
  }

  void _showSpeechError(SpeechTranscriptionFailure failure) {
    final message = switch (failure) {
      SpeechTranscriptionFailure.microphonePermissionDenied =>
        'Microphone permission is required to dictate notes. You can still type notes.',
      SpeechTranscriptionFailure.noSpeech =>
        'No speech was detected. Please try recording again.',
      SpeechTranscriptionFailure.unavailable =>
        'Speech recognition is currently unavailable. You can enter meeting notes manually instead.',
      SpeechTranscriptionFailure.network =>
        'Speech recognition could not connect to its recognition service. Check your connection or enter notes manually.',
      SpeechTranscriptionFailure.failed =>
        'Speech recognition could not complete. Please try again or enter notes manually.',
    };
    _showMessage(message, FeedbackKind.error);
  }

  void _showNoSpeechMessage() {
    _showMessage('No speech was detected. Please try recording again.');
  }

  void _scheduleSpeechResultTimeout() {
    _speechResultTimeout?.cancel();
    _speechResultTimeout = Timer(const Duration(seconds: 3), () {
      if (!mounted || !_speechSessionActive) return;
      setState(() => _speechSessionActive = false);
      if (!_receivedSpeech) _showNoSpeechMessage();
    });
  }

  Future<bool> _confirmSpeechPermission() async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Use Speech Dictation?'),
            content: const Text(
              'AI-BizWise needs microphone access to dictate meeting notes. '
              'The device speech recognizer may process audio on the device '
              'or through its speech provider. This app does not save an audio '
              'recording. You can continue typing notes instead.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Not now'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Continue'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showMessage(
    String message, [
    FeedbackKind kind = FeedbackKind.warning,
  ]) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(appFeedback(message, kind));
  }

  String get _formattedRecordingDuration {
    final minutes = _recordingDuration.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = _recordingDuration.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final hours = _recordingDuration.inHours;
    return hours > 0
        ? '${hours.toString().padLeft(2, '0')}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  Future<void> _generateSummary() async {
    if (_isGenerating ||
        _isSaving ||
        _isTranscribingMedia ||
        _isRecordingSpeech ||
        _isStartingSpeech ||
        _speechSessionActive) {
      return;
    }
    final notes = _notesController.text.trim();
    if (notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          'Please enter meeting notes before generating a summary.',
          FeedbackKind.warning,
        ),
      );
      return;
    }
    if (notes.length > GeminiService.maxMeetingNotesLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          'Meeting notes are too long. Shorten them before generating a summary.',
          FeedbackKind.warning,
        ),
      );
      return;
    }

    setState(() => _isGenerating = true);
    try {
      final result = await _geminiService.generateMeetingSummary(
        meetingNotes: notes,
      );
      if (mounted) {
        setState(() {
          _generatedSummary = result;
          _generatedNewSummary = true;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(meetingSummaryErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _save() async {
    if (_isSaving ||
        _isGenerating ||
        _isTranscribingMedia ||
        _isStartingSpeech ||
        _isRecordingSpeech ||
        _speechSessionActive ||
        !_formKey.currentState!.validate()) {
      return;
    }
    final date = _meetingDate;
    final summary = _generatedSummary;
    if (date == null || summary == null) return;

    setState(() => _isSaving = true);
    try {
      final meeting = widget.meeting;
      if (meeting == null) {
        await _meetingSummaryService.createMeetingSummary(
          title: _titleController.text,
          meetingDate: date,
          meetingNotes: _notesController.text,
          aiSummary: summary,
          inputMethod: _inputMethod,
        );
      } else {
        await _meetingSummaryService.updateMeetingSummary(
          summaryId: meeting.summaryId,
          title: _titleController.text,
          meetingDate: date,
          meetingNotes: _notesController.text,
          aiSummary: summary,
          inputMethod: _inputMethod,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(meetingSummaryErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _chooseDate(FormFieldState<DateTime> field) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _meetingDate ?? DateUtils.dateOnly(DateTime.now()),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (selected != null) {
      setState(() => _meetingDate = selected);
      field.didChange(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final animationDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final summary = _generatedSummary;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit Meeting Summary' : 'New Meeting Summary',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      maxLength: 120,
                      enabled:
                          !_isGenerating && !_isTranscribingMedia && !_isSaving,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Meeting Title',
                        prefixIcon: Icon(Icons.title),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter a meeting title.';
                        }
                        if (value.trim().length > 120) {
                          return 'Meeting title must be 120 characters or fewer.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    FormField<DateTime>(
                      initialValue: _meetingDate,
                      validator: (value) =>
                          value == null ? 'Select a meeting date.' : null,
                      builder: (field) => InkWell(
                        onTap:
                            _isSaving || _isGenerating || _isTranscribingMedia
                            ? null
                            : () => _chooseDate(field),
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Meeting Date',
                            prefixIcon: const Icon(
                              Icons.calendar_today_outlined,
                            ),
                            errorText: field.errorText,
                          ),
                          child: Text(
                            _meetingDate == null
                                ? 'Select meeting date'
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(_meetingDate!),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Meeting Content',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed:
                          _isTranscribingMedia ||
                              _isGenerating ||
                              _isSaving ||
                              _isStartingSpeech ||
                              _isRecordingSpeech ||
                              _speechSessionActive
                          ? null
                          : _pickMeetingMedia,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('Upload Meeting Recording'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.aiAccent,
                        side: const BorderSide(color: AppColors.aiBorder),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Audio only · MP3, M4A, WAV, AAC, FLAC · Maximum 10 MB. Audio recordings are sent to Google Gemini for transcription and are not saved to Firebase Storage. Usage charges may apply.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (_selectedMedia case final file?) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: AppColors.aiContainer,
                        shape: AppCardStyles.ai,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.audiotrack_outlined,
                                    color: AppColors.aiAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          file.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleSmall,
                                        ),
                                        Text(
                                          'Audio · ${_formatFileSize(_selectedMediaSize ?? 0)}',
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Remove selected file',
                                    onPressed: _isTranscribingMedia
                                        ? null
                                        : () => setState(() {
                                            _selectedMedia = null;
                                            _selectedMediaType = null;
                                            _selectedMediaSize = null;
                                          }),
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _isTranscribingMedia
                                    ? null
                                    : _processMeetingMedia,
                                icon: _isTranscribingMedia
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.surface,
                                        ),
                                      )
                                    : const Icon(Icons.transcribe_outlined),
                                label: Text(
                                  _isTranscribingMedia
                                      ? 'Processing meeting file...'
                                      : 'Transcribe',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.aiAccent,
                                  foregroundColor: AppColors.surface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (_isTranscribingMedia) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Sending meeting content to Gemini and preparing an editable transcript...',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.aiAccent,
                        ),
                      ),
                    ],
                    if (_transcriptSourceName case final sourceName?) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Transcript from $sourceName. Review and edit the transcript below before generating a summary.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _notesController,
                      minLines: 5,
                      maxLines: 10,
                      maxLength: GeminiService.maxMeetingNotesLength,
                      maxLengthEnforcement: MaxLengthEnforcement.none,
                      enabled:
                          !_isGenerating &&
                          !_isTranscribingMedia &&
                          !_isSaving &&
                          !_isRecordingSpeech &&
                          !_isStartingSpeech &&
                          !_speechSessionActive,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        labelText: 'Meeting Notes',
                        hintText:
                            'Enter the discussion points, decisions, and other important information.',
                        helperText:
                            'Use natural notes. Typed notes are sent when you generate a summary; selected media is sent only when you request transcription.',
                        prefixIcon: Icon(
                          Icons.notes_outlined,
                          color: AppColors.aiAccent,
                        ),
                        alignLabelWithHint: true,
                      ),
                      validator: (value) {
                        final notes = value?.trim() ?? '';
                        if (notes.isEmpty) {
                          return 'Please enter meeting notes before generating a summary.';
                        }
                        if (notes.length >
                            GeminiService.maxMeetingNotesLength) {
                          return 'Meeting notes must be ${GeminiService.maxMeetingNotesLength} characters or fewer.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Or dictate a short note using your device speech recognizer. It may stop after a pause or the device timeout, so it is not intended for recording a full meeting. Recognition may use your device or its speech provider; get participants’ consent before dictating sensitive meeting content.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    if (_isRecordingSpeech)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.fiber_manual_record,
                                color: AppColors.error,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Listening For Dictation',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    Text(_formattedRecordingDuration),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _stopVoiceInput,
                                icon: const Icon(Icons.stop),
                                label: const Text('Stop'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed:
                            _isStartingSpeech ||
                                _speechSessionActive ||
                                _isTranscribingMedia ||
                                _isGenerating ||
                                _isSaving
                            ? null
                            : _startVoiceInput,
                        icon: _isStartingSpeech
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.mic_none),
                        label: Text(
                          _isStartingSpeech
                              ? 'Preparing speech recognition...'
                              : _isTranscribingMedia
                              ? 'Processing meeting file...'
                              : _speechSessionActive
                              ? 'Finalizing transcript...'
                              : 'Dictate notes',
                        ),
                      ),
                    if (_isEditing &&
                        _notesChanged &&
                        _generatedSummary == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Your notes changed. Generate a new summary before saving so the saved AI summary is not outdated.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Generate AI Summary',
                      isLoading: _isGenerating,
                      backgroundColor: AppColors.aiAccent,
                      onPressed:
                          _isSaving ||
                              _isTranscribingMedia ||
                              _isStartingSpeech ||
                              _isRecordingSpeech ||
                              _speechSessionActive
                          ? null
                          : _generateSummary,
                    ),
                    AnimatedSwitcher(
                      duration: animationDuration,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInOut,
                      child: _isGenerating
                          ? const Padding(
                              key: ValueKey('meeting-summary-loading'),
                              padding: EdgeInsets.only(top: 12),
                              child: Text(
                                'Analyzing meeting notes...',
                                textAlign: TextAlign.center,
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('meeting-summary-not-loading'),
                            ),
                    ),
                    AnimatedSwitcher(
                      duration: animationDuration,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInOut,
                      child: summary != null
                          ? Padding(
                              key: ValueKey(
                                _generatedNewSummary
                                    ? 'meeting-summary-new-${summary.hashCode}'
                                    : 'meeting-summary-existing-${summary.hashCode}',
                              ),
                              padding: const EdgeInsets.only(top: 28),
                              child: Card(
                                color: AppColors.aiContainer,
                                shape: AppCardStyles.ai,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: MeetingSummaryContentWidget(
                                    content: summary,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('meeting-summary-empty'),
                            ),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: _isEditing ? 'Save changes' : 'Save summary',
                      isLoading: _isSaving,
                      onPressed:
                          _generatedSummary == null ||
                              _isGenerating ||
                              _isTranscribingMedia ||
                              _isStartingSpeech ||
                              _isRecordingSpeech ||
                              _speechSessionActive
                          ? null
                          : _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
