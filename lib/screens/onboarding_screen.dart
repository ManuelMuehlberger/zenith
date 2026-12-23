import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../models/user_data.dart';
import '../screens/app_wrapper.dart';
import '../services/export_import_service.dart';
import '../services/user_service.dart';
import '../utils/unit_converter.dart';
import '../widgets/onboarding/completion_page.dart';
import '../widgets/onboarding/profile_setup_pages.dart';
import '../widgets/onboarding/welcome_page.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static final Logger _logger = Logger('OnboardingScreen');
  static const double _backSwipeEdgeWidth = 36;
  static const double _backSwipeTriggerDistance = 72;
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isTrackingBackSwipe = false;
  double _backSwipeDistance = 0;

  // User data
  late TextEditingController _nameController;
  late FocusNode _nameFocusNode;
  int _age = 25;
  Gender? _gender;
  Units? _units;
  double _weight = Gender.ratherNotSay.defaultStartingWeight(Units.metric);
  bool _hasCustomizedWeight = false;

  @override
  void initState() {
    super.initState();
    _logger.info('Starting onboarding flow');
    _nameController = TextEditingController();
    _nameFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _logger.fine('Disposing onboarding flow at page $_currentPage');
    _pageController.dispose();
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            _buildPageView(),
            if (_currentPage > 0)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _backSwipeEdgeWidth,
                child: _buildBackSwipeRegion(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageView() {
    return PageView(
      controller: _pageController,
      physics: const NeverScrollableScrollPhysics(),
      onPageChanged: (index) {
        _logger.fine('Onboarding page changed from $_currentPage to $index');
        setState(() {
          _currentPage = index;
        });
      },
      children: [
        WelcomePage(
          onRestoreBackup: _handleRestoreBackup,
          onNewUser: _nextPage,
        ),
        NamePage(
          nameController: _nameController,
          nameFocusNode: _nameFocusNode,
          onNext: _nextPage,
          onBack: _previousPage,
        ),
        AgePage(
          age: _age,
          onAgeChanged: (value) => setState(() => _age = value),
          onNext: _nextPage,
          onBack: _previousPage,
        ),
        GenderPage(
          gender: _gender,
          onGenderChanged: _updateGender,
          onNext: _nextPage,
          onBack: _previousPage,
        ),
        UnitsPage(
          units: _units,
          onUnitsChanged: _updateUnits,
          onNext: _nextPage,
          onBack: _previousPage,
        ),
        WeightPage(
          weight: _weight,
          units: _units ?? Units.metric,
          onWeightChanged: (value) => setState(() {
            _weight = value;
            _hasCustomizedWeight = true;
          }),
          onNext: _nextPage,
          onBack: _previousPage,
        ),
        CompletionPage(
          name: _nameController.text,
          isLoading: false,
          onComplete: _completeOnboarding,
        ),
      ],
    );
  }

  Widget _buildBackSwipeRegion() {
    return GestureDetector(
      key: const ValueKey('onboardingBackSwipeRegion'),
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: _handleBackSwipeStart,
      onHorizontalDragUpdate: _handleBackSwipeUpdate,
      onHorizontalDragEnd: _handleBackSwipeEnd,
      onHorizontalDragCancel: _resetBackSwipe,
      child: const SizedBox.expand(),
    );
  }

  void _handleBackSwipeStart(DragStartDetails details) {
    _isTrackingBackSwipe =
        _currentPage > 0 && details.globalPosition.dx <= _backSwipeEdgeWidth;
    _backSwipeDistance = 0;
  }

  void _handleBackSwipeUpdate(DragUpdateDetails details) {
    if (!_isTrackingBackSwipe) {
      return;
    }

    final delta = details.primaryDelta ?? 0;
    if (delta <= 0) {
      return;
    }

    _backSwipeDistance += delta;
    if (_backSwipeDistance < _backSwipeTriggerDistance) {
      return;
    }

    _logger.fine('Edge swipe detected; returning to page ${_currentPage - 1}');
    _isTrackingBackSwipe = false;
    _backSwipeDistance = 0;
    _previousPage();
  }

  void _handleBackSwipeEnd(DragEndDetails details) {
    _resetBackSwipe();
  }

  void _resetBackSwipe() {
    _isTrackingBackSwipe = false;
    _backSwipeDistance = 0;
  }

  void _nextPage() {
    if (_currentPage < 6) {
      _logger.fine(
        'Advancing onboarding from page $_currentPage to ${_currentPage + 1}',
      );
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _updateGender(Gender value) {
    setState(() {
      _gender = value;
      _syncDefaultWeightIfNeeded();
    });
  }

  void _updateUnits(Units value) {
    setState(() {
      _units = value;
      _syncDefaultWeightIfNeeded();
    });
  }

  void _syncDefaultWeightIfNeeded() {
    if (_hasCustomizedWeight) {
      return;
    }

    _weight = (_gender ?? Gender.ratherNotSay).defaultStartingWeight(
      _units ?? Units.metric,
    );
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _logger.fine(
        'Returning onboarding from page $_currentPage to ${_currentPage - 1}',
      );
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _handleRestoreBackup() async {
    _logger.info('Starting onboarding backup restore flow');
    //full-screen loading indicator
    unawaited(
      showCupertinoModalPopup(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const CupertinoAlertDialog(
            title: Text('Restoring Backup'),
            content: Padding(
              padding: EdgeInsets.only(top: 20.0),
              child: CupertinoActivityIndicator(radius: 15.0),
            ),
          );
        },
      ),
    );

    try {
      final success = await ExportImportService.instance.importData();

      // Pop the loading dialog
      if (mounted) Navigator.of(context).pop();

      if (success) {
        _logger.info('Backup restore completed successfully during onboarding');
        // Load the user profile to ensure it's available in UserService
        await UserService.instance.loadUserProfile();
        // UserService's saveUserProfile (called by import) already marks onboarding complete.
        // If a profile exists, isOnboardingComplete will be true.

        if (mounted) {
          unawaited(
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const AppWrapper()),
              (Route<dynamic> route) => false,
            ),
          );
        }
      } else {
        _logger.warning(
          'Backup restore was cancelled or returned unsuccessful result',
        );
        // Import was cancelled or failed (e.g., user cancelled file picker)
        if (mounted) {
          _showErrorDialog(
            'Restore Cancelled',
            'Backup restore was cancelled or no file was selected.',
          );
        }
      }
    } catch (e, stackTrace) {
      _logger.severe('Backup restore failed during onboarding', e, stackTrace);
      // Pop the loading dialog if it's still there
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        _showErrorDialog(
          'Restore Failed',
          'Could not restore from backup: ${e.toString()}. Please ensure the file is a valid backup and try again.',
        );
      }
    }
  }

  Future<void> _completeOnboarding() async {
    _logger.info(
      'Completing onboarding with name=${_nameController.text.trim()} age=$_age units=$_units',
    );
    unawaited(
      showCupertinoModalPopup(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const CupertinoAlertDialog(
            title: Text('Setting up your profile...'),
            content: Padding(
              padding: EdgeInsets.only(top: 20.0),
              child: CupertinoActivityIndicator(radius: 15.0),
            ),
          );
        },
      ),
    );

    try {
      final birthdate = DateTime(DateTime.now().year - _age, 1, 1);
      final weightHistory = [
        WeightEntry(
          timestamp: DateTime.now(),
          value: UnitConverter.toKg(_weight, _units ?? Units.metric),
        ),
      ];

      final profile = UserData(
        name: _nameController.text.trim(),
        birthdate: birthdate,
        gender: _gender ?? Gender.ratherNotSay,
        units: _units ?? Units.metric,
        weightHistory: weightHistory,
        createdAt: DateTime.now(),
        theme: 'system',
      );

      await UserService.instance.saveUserProfile(profile);

      _logger.info('Onboarding completed successfully for ${profile.name}');
      if (mounted) {
        Navigator.of(context).pop();
        unawaited(
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const AppWrapper()),
            (Route<dynamic> route) => false,
          ),
        );
      }
    } catch (e, stackTrace) {
      _logger.severe('Failed to complete onboarding', e, stackTrace);
      if (mounted) {
        Navigator.of(context).pop(); // Pop loading dialog
        _showErrorDialog(
          'Setup Failed',
          'Failed to save profile: ${e.toString()}',
        );
      }
    }
  }

  void _showErrorDialog(String title, String message) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            child: const Text('OK'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
