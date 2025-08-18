import 'package:flutter/material.dart';
import 'package:safespend/UTAMA/HOME/homepage.dart';
import 'package:safespend/UTAMA/TRANSAKSI/transaksipage.dart';
import 'package:safespend/UTAMA/ANALISIS/analisispage.dart';
import 'package:safespend/UTAMA/PROFILE/profilepage.dart';
import 'package:safespend/navbar.dart';
import 'package:safespend/CHATBOT/chatbot.dart';

class GlobalFloatingButton {
  static final GlobalFloatingButton _instance =
      GlobalFloatingButton._internal();
  factory GlobalFloatingButton() => _instance;
  GlobalFloatingButton._internal();

  OverlayEntry? _overlayEntry;
  final GlobalKey<_LinearFloatingMenuState> _menuKey = GlobalKey();

  void show(BuildContext context) {
    if (_overlayEntry != null) return;

    final screenSize = MediaQuery.of(context).size;
    final defaultPosition = Offset(
      screenSize.width - 85,
      screenSize.height - 175,
    );

    _overlayEntry = OverlayEntry(
      builder: (context) => LinearFloatingMenu(
        key: _menuKey,
        initialPosition: defaultPosition,
        onClose: hide,
        screenSize: screenSize,
      ),
    );

    Overlay.of(context, rootOverlay: true).insert(_overlayEntry!);
  }

  void hide({bool animated = true}) {
    if (_menuKey.currentState != null && animated) {
      _menuKey.currentState!.fadeOut(() {
        _overlayEntry?.remove();
        _overlayEntry = null;
      });
    } else {
      _overlayEntry?.remove();
      _overlayEntry = null;
    }
  }

  bool get isVisible => _overlayEntry != null;
}

class LinearFloatingMenu extends StatefulWidget {
  final Offset initialPosition;
  final VoidCallback onClose;
  final Size screenSize;

  const LinearFloatingMenu({
    Key? key,
    required this.initialPosition,
    required this.onClose,
    required this.screenSize,
  }) : super(key: key);

  @override
  State<LinearFloatingMenu> createState() => _LinearFloatingMenuState();
}

class _LinearFloatingMenuState extends State<LinearFloatingMenu>
    with TickerProviderStateMixin {
  late Offset position;
  bool isExpanded = false;
  bool isDragging = false;

  late AnimationController _fadeController;
  late AnimationController _expansionController;
  late AnimationController _scaleController;

  late Animation<double> _fadeAnimation;
  late Animation<double> _expansionAnimation;
  late Animation<double> _scaleAnimation;
  final List<MenuItemData> menuItems = [
    MenuItemData(
      label: 'Chat',
      image: 'assets/images/chat.png',
      color: Colors.blue,
      targetPage: Chatbot(),
      navIndex: 2,
    ),
    MenuItemData(
      icon: Icons.home,
      label: 'Home',
      color: Colors.black,
      targetPage: HomePage(),
      navIndex: 0,
    ),
    MenuItemData(
      icon: Icons.assignment,
      label: 'Transaksi',
      color: Colors.black,
      targetPage: TransaksiPage(),
      navIndex: 1,
    ),
    MenuItemData(
      icon: Icons.bar_chart,
      label: 'Analisis',
      color: Colors.black,
      targetPage: AnalisisPage(),
      navIndex: 3,
    ),
    MenuItemData(
      icon: Icons.person,
      label: 'Profile',
      color: Colors.black,
      targetPage: ProfilePage(),
      navIndex: 4,
    ),
  ];

  //ANIMASI OUT
  void fadeOut(VoidCallback onComplete) {
    _fadeController.reverse().then((_) {
      onComplete();
    });
  }

  @override
  void initState() {
    super.initState();
    position = widget.initialPosition;
    _initializeAnimations();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _expansionController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _expansionAnimation = CurvedAnimation(
      parent: _expansionController,
      curve: Curves.easeOutBack,
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeInOut),
    );

    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _expansionController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  bool _shouldExpandUpward() {
    return position.dy > widget.screenSize.height * 0.5;
  }

  Widget _buildLinearMenuBox() {
    if (!isExpanded) return const SizedBox.shrink();

    const buttonSize = 50.0;
    const spacing = 8.0;
    const boxPadding = 12.0;

    final expandUpward = _shouldExpandUpward();
    final dividerHeight = 1.0;
    final totalDividers = menuItems.length - 1;
    final boxHeight = (buttonSize * menuItems.length) +
        (spacing * (menuItems.length - 1)) +
        (dividerHeight * totalDividers) +
        (boxPadding * 2);
    final boxWidth = buttonSize + (boxPadding * 1.5);

    double boxX = position.dx + 28 - (boxWidth / 2);
    double boxY;

    if (expandUpward) {
      boxY = position.dy - boxHeight - 10;
    } else {
      boxY = position.dy + 56 + 10;
    }

    // Pastikan box FLOATING tidak keluar dari layar
    const margin = 20.0;
    boxX = boxX.clamp(margin, widget.screenSize.width - boxWidth - margin);
    boxY = boxY.clamp(margin + kToolbarHeight,
        widget.screenSize.height - boxHeight - margin - 50);

    return AnimatedBuilder(
      animation: _expansionAnimation,
      builder: (context, child) {
        return Positioned(
          left: boxX,
          top: boxY,
          child: Transform.scale(
            scale: _expansionAnimation.value.clamp(0.0, 1.0),
            child: Opacity(
              opacity: _expansionAnimation.value.clamp(0.0, 1.0),
              child: Container(
                width: boxWidth,
                height: boxHeight,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(boxPadding),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: _buildMenuItemsWithDividers(buttonSize),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildMenuItemsWithDividers(double buttonSize) {
    List<Widget> widgets = [];

    for (int i = 0; i < menuItems.length; i++) {
      widgets.add(_buildMenuButton(
        menuItems[i],
        buttonSize,
        iconSize: 23.0,
      ));

      // DIVIDER JARAK
      if (i < menuItems.length - 1) {
        widgets.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 4.0),
          height: 1.0,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                Colors.grey.withOpacity(0.3),
                Colors.transparent,
              ],
            ),
          ),
        ));
      }
    }

    return widgets;
  }

  Widget _buildMenuButton(MenuItemData item, double size, {double? iconSize}) {
    final defaultIconSize = iconSize ?? (size * 0.5);
    return Container(
      width: size,
      height: size,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigateToPage(item.targetPage!),
          splashColor: item.color.withOpacity(0.2),
          highlightColor: item.color.withOpacity(0.1),
          child: Center(
            child: item.image != null
                ? Image.asset(
                    item.image!,
                    width: defaultIconSize,
                    height: defaultIconSize,
                    fit: BoxFit.contain,
                  )
                : Icon(
                    item.icon,
                    color: item.color,
                    size: defaultIconSize,
                  ),
          ),
        ),
      ),
    );
  }

  void _navigateToPage(Widget page) {
    _toggleExpansion();
    widget.onClose();

    // Jika Chatbot, langsung push tanpa BottomNavBar
    if (page is Chatbot) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => Chatbot()),
      );
      return;
    } else {
      // Untuk halaman lain, navigasi via BottomNavBar
      final matchedItem = menuItems.firstWhere(
          (item) => item.targetPage.runtimeType == page.runtimeType);

      final int targetIndex = matchedItem.navIndex;

      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              BottomNavBar(initialIndex: targetIndex),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
        (Route<dynamic> route) => false,
      );
    }
  }

  void _toggleExpansion() {
    setState(() {
      isExpanded = !isExpanded;
    });

    if (isExpanded) {
      _expansionController.forward();
      _fadeController.animateTo(0.6);
    } else {
      _expansionController.reverse();
      _fadeController.animateTo(1.0);
    }
  }

  void _onPanStart() {
    if (isExpanded) return;
    setState(() {
      isDragging = true;
    });
    _scaleController.forward();
  }

  void _onPanEnd() {
    if (isExpanded) return;
    setState(() {
      isDragging = false;
    });
    _scaleController.reverse();
    _snapToEdge();
  }

  void _snapToEdge() {
    const margin = 20.0;
    const buttonSize = 60.0;

    final isLeftSide =
        position.dx + buttonSize / 2 < widget.screenSize.width / 2;

    final double snappedX =
        isLeftSide ? margin : widget.screenSize.width - buttonSize - margin;

    final double snappedY = position.dy.clamp(
      margin + kToolbarHeight,
      widget.screenSize.height - buttonSize - margin - 100,
    );

    setState(() {
      position = Offset(snappedX, snappedY);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (isExpanded)
          AnimatedBuilder(
            animation: _expansionAnimation,
            builder: (context, child) {
              final overlayOpacity =
                  (_expansionAnimation.value * 0.2).clamp(0.0, 1.0);
              return Opacity(
                opacity: overlayOpacity,
                child: GestureDetector(
                  onTap: _toggleExpansion,
                  child: Container(
                    width: widget.screenSize.width,
                    height: widget.screenSize.height,
                    color: Colors.black,
                  ),
                ),
              );
            },
          ),

        _buildLinearMenuBox(),

        // Main floating button
        AnimatedBuilder(
          animation: Listenable.merge([_fadeAnimation, _scaleAnimation]),
          builder: (context, child) {
            final fadeValue = _fadeAnimation.value.clamp(0.0, 1.0);
            final scaleValue = _scaleAnimation.value.clamp(0.0, 1.0);

            return Positioned(
              left: position.dx,
              top: position.dy,
              child: Transform.scale(
                scale: scaleValue,
                child: Opacity(
                  opacity: fadeValue,
                  child: GestureDetector(
                    onPanStart: (_) => _onPanStart(),
                    onPanUpdate: (details) {
                      if (!isExpanded) {
                        setState(() {
                          position += details.delta;
                        });
                      }
                    },
                    onPanEnd: (_) => _onPanEnd(),
                    onTap: _toggleExpansion,
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isExpanded
                            ? const Color(0xFF03346E)
                            : const Color(0xFF03346E).withOpacity(0.9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _toggleExpansion,
                          child: Center(
                            child: AnimatedRotation(
                              turns: isExpanded ? 0.0 : 0.5,
                              duration: const Duration(milliseconds: 300),
                              child: Icon(
                                isExpanded ? Icons.close : Icons.apps,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class MenuItemData {
  final IconData? icon;
  final String label;
  final Color color;
  final Widget? targetPage;
  final String? image;
  final int navIndex;

  MenuItemData({
    this.icon,
    required this.label,
    required this.color,
    this.targetPage,
    this.image,
    required this.navIndex,
  });
}

mixin FloatingButtonMixin<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showFloatingButton();
    });
  }

  @override
  void dispose() {
    //GlobalFloatingButton().hide(animated: false); // hilang tanpa transisi
    _hideFloatingButton();
    super.dispose();
  }

  void _showFloatingButton() {
    if (mounted) {
      GlobalFloatingButton().show(context);
    }
  }

  void _hideFloatingButton() {
    GlobalFloatingButton().hide();
  }

  void toggleFloatingButton() {
    if (GlobalFloatingButton().isVisible) {
      _hideFloatingButton();
    } else {
      _showFloatingButton();
    }
  }
}
