import 'package:flutter/material.dart';
import '../../../models/category_model.dart';

class CategoryCard extends StatelessWidget {
  final CategoryModel category;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoryCard({
    super.key,
    required this.category,
    required this.isSelected,
    required this.onTap,
  });

  static const Color _accent = Color(0xFFD81B78);
  static const Color _ink = Color(0xFF302630);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final imageSize = width < 360 ? 66.0 : 72.0;

    return SizedBox(
      width: width < 360 ? 82 : 90,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: category.title,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: imageSize + 8,
                  height: imageSize + 8,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? _accent : Colors.white,
                    border: Border.all(
                      color: isSelected
                          ? _accent
                          : const Color(0xFFF0E7EC),
                      width: isSelected ? 1.8 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (isSelected ? _accent : Colors.black)
                            .withOpacity(isSelected ? .13 : .045),
                        blurRadius: isSelected ? 14 : 9,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: category.image.isEmpty
                        ? Container(
                            color: const Color(0xFFFFF3F8),
                            child: const Icon(
                              Icons.diamond_outlined,
                              color: _accent,
                              size: 27,
                            ),
                          )
                        : Image.network(
                            category.image,
                            fit: BoxFit.cover,
                            width: imageSize,
                            height: imageSize,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return Container(
                                color: const Color(0xFFFFF7FA),
                                alignment: Alignment.center,
                                child: const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.7,
                                    color: _accent,
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xFFFFF3F8),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.image_not_supported_outlined,
                                color: _accent,
                                size: 24,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  category.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? _accent : _ink,
                    fontSize: 11.5,
                    height: 1.15,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    letterSpacing: .1,
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: isSelected ? 22 : 5,
                  height: 3,
                  decoration: BoxDecoration(
                    color: isSelected ? _accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
