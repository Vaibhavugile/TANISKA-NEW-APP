
import 'package:flutter/material.dart';

class OrderNotesSection extends StatelessWidget {
  final TextEditingController controller;

  const OrderNotesSection({
    super.key,
    required this.controller,
  });

  static const Color primary = Color(0xffE91E63);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffF1E9ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.edit_note_rounded,
                color: primary,
                size: 20,
              ),
              SizedBox(width: 9),
              Text(
                'Order Notes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xff29232B),
                ),
              ),
              SizedBox(width: 6),
              Text(
                '(Optional)',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          const Text(
            'Add delivery instructions if needed.',
            style: TextStyle(
              color: Color(0xff89818A),
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            maxLength: 250,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Example: Please call before delivery.',
              hintStyle: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
              counterStyle: const TextStyle(fontSize: 10),
              contentPadding: const EdgeInsets.all(12),
              filled: true,
              fillColor: const Color(0xffFAF8FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xffEEE8EC),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: primary,
                  width: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
