import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Read-only row of five stars, e.g. for a review card or a seller summary.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 18});

  /// 0..5; halves are rounded to the nearest whole star.
  final num rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final filled = rating.round().clamp(0, 5);
    return Semantics(
      label: 'Rating $filled dari 5',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 1; star <= 5; star++)
            Icon(
              star <= filled ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: star <= filled ? AppColors.yellow : AppColors.line,
            ),
        ],
      ),
    );
  }
}

/// Tappable 1..5 star picker used by the review form.
///
/// Works as a [FormField], so the form can refuse to submit without a rating.
class RatingPicker extends FormField<int> {
  RatingPicker({
    super.key,
    super.initialValue,
    ValueChanged<int>? onChanged,
    double size = 40,
  }) : super(
         validator: (value) =>
             value == null || value < 1 ? 'Pilih rating 1–5 bintang.' : null,
         builder: (field) {
           final value = field.value ?? 0;
           return Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Wrap(
                 crossAxisAlignment: WrapCrossAlignment.center,
                 children: [
                   for (var star = 1; star <= 5; star++)
                     IconButton(
                       key: ValueKey('rating-star-$star'),
                       tooltip: '$star bintang',
                       padding: EdgeInsets.zero,
                       constraints: BoxConstraints.tight(Size(size + 4, size + 4)),
                       onPressed: () {
                         field.didChange(star);
                         onChanged?.call(star);
                       },
                       icon: Icon(
                         star <= value
                             ? Icons.star_rounded
                             : Icons.star_outline_rounded,
                         size: size,
                         color: star <= value ? AppColors.yellow : AppColors.muted,
                       ),
                     ),
                   const SizedBox(width: 10, height: 1),
                   Text(
                     value == 0 ? 'Belum dipilih' : ratingLabel(value),
                     style: const TextStyle(
                       color: AppColors.inkSoft,
                       fontWeight: FontWeight.w700,
                     ),
                   ),
                 ],
               ),
               if (field.hasError)
                 Padding(
                   padding: const EdgeInsets.only(top: 6),
                   child: Text(
                     field.errorText!,
                     style: TextStyle(
                       color: Theme.of(field.context).colorScheme.error,
                       fontSize: 12,
                     ),
                   ),
                 ),
             ],
           );
         },
       );
}

/// Short words for each rating, shown next to the picker.
String ratingLabel(int rating) => switch (rating) {
  1 => 'Sangat buruk',
  2 => 'Kurang',
  3 => 'Cukup',
  4 => 'Baik',
  5 => 'Sangat baik',
  _ => '',
};
