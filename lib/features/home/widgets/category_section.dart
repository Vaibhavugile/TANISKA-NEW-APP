import 'package:flutter/material.dart';

import '../../../models/category_model.dart';
import '../../../services/category_service.dart';
import 'category_card.dart';

class CategorySection extends StatefulWidget {
  final Function(CategoryModel?) onCategorySelected;

  const CategorySection({
    super.key,
    required this.onCategorySelected,
  });

  @override
  State<CategorySection> createState() => _CategorySectionState();
}

class _CategorySectionState extends State<CategorySection> {
  final CategoryService _service = CategoryService();
  String? selectedId;
  bool _firstCategoryLoaded = false;

  static const Color _accent = Color(0xFFD81B78);
  static const Color _ink = Color(0xFF2C252C);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 360 ? 16.0 : 20.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 3,
                height: 24,
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Shop by Category',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        SizedBox(
          height: width < 360 ? 122 : 130,
          child: StreamBuilder<List<CategoryModel>>(
            stream: _service.getCategories(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _accent,
                    ),
                  ),
                );
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Unable to load categories',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                );
              }

              final categories = snapshot.data ?? const <CategoryModel>[];
              if (categories.isEmpty) {
                return const Center(
                  child: Text(
                    'No categories available',
                    style: TextStyle(
                      color: Color(0xFF8A8088),
                      fontSize: 12,
                    ),
                  ),
                );
              }

              if (!_firstCategoryLoaded) {
                _firstCategoryLoaded = true;
                final firstCategory = categories.first;
                selectedId = firstCategory.id;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) widget.onCategorySelected(firstCategory);
                });
              }

              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final category = categories[index];
                  return CategoryCard(
                    category: category,
                    isSelected: selectedId == category.id,
                    onTap: () {
                      if (selectedId == category.id) return;
                      setState(() => selectedId = category.id);
                      widget.onCategorySelected(category);
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
