import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../models/schedule.dart';
import '../services/gemini_service.dart';
import '../services/location_service.dart';

class ScheduleAddScreen extends StatefulWidget {
  final Schedule? initialSchedule;
  final void Function(
    String title,
    String location,
    String departureLocation,
    DateTime date,
    String startTime,
    int bufferMinutes,
    MobilityMode mobilityMode,
    String memo,
  )
  onSave;
  const ScheduleAddScreen({
    super.key,
    required this.onSave,
    this.initialSchedule,
  });

  @override
  State<ScheduleAddScreen> createState() => _ScheduleAddScreenState();
}

class _ScheduleAddScreenState extends State<ScheduleAddScreen> {
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _departureController = TextEditingController();
  final _bufferController = TextEditingController();
  final _memoController = TextEditingController();
  final _naturalInputController = TextEditingController();
  final GeminiService _geminiService = GeminiService();
  bool _isLoadingLocation = false;

  bool _isAnalyzing = false;

  int? _selectedBufferMinutes = 10;
  MobilityMode _selectedMobilityMode = MobilityMode.walking;

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedStartTime = const TimeOfDay(hour: 9, minute: 0);

  @override
  void initState() {
    super.initState();

    final schedule = widget.initialSchedule;

    if (schedule != null) {
      _titleController.text = schedule.title;
      _locationController.text = schedule.location;
      _departureController.text = schedule.departureLocation;

      _selectedDate = schedule.date;

      final timeParts = schedule.startTime.split(':');
      if (timeParts.length == 2) {
        _selectedStartTime = TimeOfDay(
          hour: int.tryParse(timeParts[0]) ?? 9,
          minute: int.tryParse(timeParts[1]) ?? 0,
        );
      }

      _selectedBufferMinutes = schedule.bufferMinutes;
      _selectedMobilityMode = schedule.mobilityMode;
      _memoController.text = schedule.memo;
    }
  }

  Future<void> _loadCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    try {
      final location = await LocationService.getCurrentLocation();
      debugPrint('현재 GPS 좌표: ${location?.latitude}, ${location?.longitude}');

      if (!mounted) return;

      if (location != null) {
        final address = await LocationService.reverseGeocode(
          latitude: location.latitude,
          longitude: location.longitude,
        );

        if (!mounted) return;

        _departureController.text = address ?? '';
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('현재 위치를 가져오지 못했습니다: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingLocation = false;
        });
      }
    }
  }

  void _onNaturalInputChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _departureController.dispose();
    _bufferController.dispose();
    _memoController.dispose();
    _naturalInputController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: OnTimeColors.primary),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedStartTime,
    );

    if (picked != null) {
      setState(() {
        _selectedStartTime = picked;
      });
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}.${date.month.toString().padLeft(2, '0')}.'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _analyzeNaturalInput() async {
    if (_isAnalyzing) return;
    final userInput = _naturalInputController.text.trim();

    if (userInput.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('일정 내용을 입력해 주세요.')));
      return;
    }

    if (userInput.length > 100) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('일정 내용은 100자 이내로 입력해 주세요.')));
      return;
    }

    setState(() {
      _isAnalyzing = true;
    });

    try {
      final data = await _geminiService.analyzeSchedule(userInput);

      if (!mounted) return;

      setState(() {
        _titleController.text = data['title']?.toString() ?? '';
        _locationController.text = data['location']?.toString() ?? '';

        final dateText = data['date']?.toString();
        if (dateText != null) {
          final parsedDate = DateTime.tryParse(dateText);
          if (parsedDate != null) {
            _selectedDate = parsedDate;
          }
        }

        final timeText = data['startTime']?.toString();
        if (timeText != null) {
          final parts = timeText.split(':');
          if (parts.length == 2) {
            _selectedStartTime = TimeOfDay(
              hour: int.tryParse(parts[0]) ?? 9,
              minute: int.tryParse(parts[1]) ?? 0,
            );
          }
        }

        final mobility = data['mobilityMode']?.toString();
        switch (mobility) {
          case 'walking':
            _selectedMobilityMode = MobilityMode.walking;
            break;
          case 'bicycle':
            _selectedMobilityMode = MobilityMode.bicycle;
            break;
          case 'kickboard':
            _selectedMobilityMode = MobilityMode.kickboard;
            break;
          case 'driving':
            _selectedMobilityMode = MobilityMode.driving;
            break;
        }

        final aiMemo = data['memo']?.toString();

        if (aiMemo != null && aiMemo.trim().isNotEmpty) {
          _memoController.text = aiMemo;
        }
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('AI 일정 분석이 완료되었습니다.')));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('일정 분석 실패: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  InputDecoration _inputDecoration({required String hintText, IconData? icon}) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: icon == null ? null : Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OnTimeColors.background,
      appBar: AppBar(
        title: Text(
          widget.initialSchedule == null ? '일정 등록' : '일정 수정',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: OnTimeColors.background,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.initialSchedule == null
                    ? '새로운 일정을 등록해주세요.'
                    : '기존 일정을 원하는 내용으로 수정해주세요.',
                style: const TextStyle(
                  fontSize: 15,
                  color: OnTimeColors.darkBrown,
                ),
              ),

              const SizedBox(height: 20),

              // ==============================
              // AI 자연어 일정 입력
              // ==============================
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E8),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: OnTimeColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome, color: OnTimeColors.primary),
                        SizedBox(width: 8),
                        Text(
                          'AI 일정 자동 등록',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: OnTimeColors.darkBrown,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '일정 내용을 문장으로 입력하면 AI가 자동으로 정리합니다.',
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _naturalInputController,
                      maxLength: 100,
                      maxLines: 3,
                      onChanged: (_) => _onNaturalInputChanged(),
                      decoration: const InputDecoration(
                        hintText: '예: 내일 오후 2시에 도서관에서 팀 회의가 있어. 자전거로 갈 거야.',
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                        counterText: '',
                        counter: SizedBox.shrink(),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${_naturalInputController.text.length}/100자',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isAnalyzing ? null : _analyzeNaturalInput,
                        icon: _isAnalyzing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(_isAnalyzing ? 'AI 분석 중...' : 'AI 일정 분석하기'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: OnTimeColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                '일정 이름',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                decoration: _inputDecoration(
                  hintText: '예: 데이터베이스 수업',
                  icon: Icons.event_note_outlined,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                '장소',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _locationController,
                decoration: _inputDecoration(
                  hintText: '예: 공학관 301호',
                  icon: Icons.location_on_outlined,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                '일정 날짜',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),

              _SelectionTile(
                icon: Icons.calendar_today_outlined,
                value: _formatDate(_selectedDate),
                onTap: _selectDate,
              ),

              const SizedBox(height: 16),

              const Text(
                '수업 시작시간',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),

              _SelectionTile(
                icon: Icons.schedule,
                value: _formatTime(_selectedStartTime),
                onTap: _selectStartTime,
              ),

              const SizedBox(height: 16),

              const Text(
                '출발지',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _departureController,
                      decoration: _inputDecoration(
                        hintText: '예: 현재 위치 또는 집 주소',
                        icon: Icons.trip_origin,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _isLoadingLocation ? null : _loadCurrentLocation,
                    tooltip: '현재 위치 가져오기',
                    icon: _isLoadingLocation
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: OnTimeColors.primary,
                            ),
                          )
                        : const Icon(
                            Icons.my_location,
                            color: OnTimeColors.primary,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '목적지',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                '여유 시간',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final minutes in [5, 10, 15, 20])
                    ChoiceChip(
                      label: Text('$minutes분'),
                      selected: _selectedBufferMinutes == minutes,
                      onSelected: (_) {
                        setState(() {
                          _selectedBufferMinutes = minutes;
                          _bufferController.clear();
                        });
                      },
                    ),
                  ChoiceChip(
                    label: const Text('직접 입력'),
                    selected: _selectedBufferMinutes == null,
                    onSelected: (_) {
                      setState(() {
                        _selectedBufferMinutes = null;
                      });
                    },
                  ),
                ],
              ),

              if (_selectedBufferMinutes == null) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _bufferController,
                  keyboardType: TextInputType.number,
                  decoration: _inputDecoration(
                    hintText: '여유 시간을 입력해주세요',
                    icon: Icons.more_time,
                  ).copyWith(suffixText: '분'),
                ),
              ],
              // ==============================
              // 이동수단
              // ==============================

              const SizedBox(height: 16),

              const Text(
                '이동수단',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),
              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('🚶 도보'),
                    selected: _selectedMobilityMode == MobilityMode.walking,
                    onSelected: (_) {
                      setState(() {
                        _selectedMobilityMode = MobilityMode.walking;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('🚲 자전거'),
                    selected: _selectedMobilityMode == MobilityMode.bicycle,
                    onSelected: (_) {
                      setState(() {
                        _selectedMobilityMode = MobilityMode.bicycle;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('🛴 킥보드'),
                    selected: _selectedMobilityMode == MobilityMode.kickboard,
                    onSelected: (_) {
                      setState(() {
                        _selectedMobilityMode = MobilityMode.kickboard;
                      });
                    },
                  ),
                  ChoiceChip(
                    label: const Text('🚗 자동차'),
                    selected: _selectedMobilityMode == MobilityMode.driving,
                    onSelected: (_) {
                      setState(() {
                        _selectedMobilityMode = MobilityMode.driving;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              const Text(
                '메모',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: OnTimeColors.darkBrown,
                ),
              ),

              const SizedBox(height: 8),
              TextField(
                controller: _memoController,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                autocorrect: true,
                enableSuggestions: true,
                maxLines: 4,
                decoration: _inputDecoration(
                  hintText: '필요한 내용을 입력해주세요.',
                  icon: Icons.notes_outlined,
                ),
              ),

              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final title = _titleController.text.trim();
                    final location = _locationController.text.trim();
                    final bufferMinutes =
                        _selectedBufferMinutes ??
                        (int.tryParse(_bufferController.text.trim()) ?? 0);
                    final memo = _memoController.text.trim();

                    widget.onSave(
                      title,
                      location,
                      _departureController.text.trim(),
                      _selectedDate,
                      _formatTime(_selectedStartTime),
                      bufferMinutes,
                      _selectedMobilityMode,
                      memo,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: OnTimeColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    widget.initialSchedule == null ? '일정 저장' : '변경사항 저장',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 날짜 / 시간 선택 타일
// ============================================================

class _SelectionTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final VoidCallback onTap;

  const _SelectionTile({
    required this.icon,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: OnTimeColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: OnTimeColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: OnTimeColors.primary, size: 20),
            const SizedBox(width: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                color: OnTimeColors.darkBrown,
              ),
            ),
            const Spacer(),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
