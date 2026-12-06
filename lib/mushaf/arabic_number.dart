const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

String arabicNumber(int value) => value
    .toString()
    .split('')
    .map((digit) => _arabicDigits[int.parse(digit)])
    .join();
