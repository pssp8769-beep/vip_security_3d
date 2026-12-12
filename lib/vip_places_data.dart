class VipCategory {
  final int id;
  final String title;
  final int colorHex;
  bool enabled;

  VipCategory({
    required this.id,
    required this.title,
    required this.colorHex,
    this.enabled = false,
  });
}

class VipPlace {
  final String sinhalaName;
  final int categoryId;
  final double lat;
  final double lng;

  const VipPlace({
    required this.sinhalaName,
    required this.categoryId,
    required this.lat,
    required this.lng,
  });
}

class VipPlacesData {
  static List<VipCategory> getCategories() {
    return [
      VipCategory(id: 1, title: "1. රාජ්‍ය සහ පරිපාලන (රතු)", colorHex: 0xFFE53935, enabled: false),
      VipCategory(id: 2, title: "2. ආරක්ෂක මධ්‍යස්ථාන (තද නිල්)", colorHex: 0xFF1E88E5, enabled: false),
      VipCategory(id: 3, title: "3. තානාපති කාර්යාල (දම්)", colorHex: 0xFF9C27B0, enabled: true),
      VipCategory(id: 4, title: "4. තරු පන්තියේ හෝටල් (රන්වන්)", colorHex: 0xFFFFB300, enabled: false),
      VipCategory(id: 5, title: "5. හෙලිපෑඩ් සහ වරාය (තැඹිලි)", colorHex: 0xFFFF7043, enabled: false),
      VipCategory(id: 6, title: "6. VIP රෝහල් (වෛද්‍ය රතු)", colorHex: 0xFFEF5350, enabled: false),
      VipCategory(id: 7, title: "7. සම්මන්ත්‍රණ සහ ක්‍රීඩා (තද කොළ)", colorHex: 0xFF2E7D32, enabled: false),
      VipCategory(id: 8, title: "8. ඓතිහාසික සහ ආගමික (ලා නිල්)", colorHex: 0xFF29B6F6, enabled: false),
      VipCategory(id: 9, title: "9. ගිනි නිවීම් සහ පොලීසිය (තද රතු)", colorHex: 0xFFD32F2F, enabled: false),
      VipCategory(id: 10, title: "10. යුද හමුදා කඳවුරු (ඔලිව් කොළ)", colorHex: 0xFF7CB342, enabled: false),
      VipCategory(id: 11, title: "11. ප්‍රධාන කලර් ලයිට් (රන්වන් කහ)", colorHex: 0xFFFDD835, enabled: false),
    ];
  }

  static const List<VipPlace> allPlaces = [
    // 1. රාජ්‍ය සහ පරිපාලන
    VipPlace(sinhalaName: "ජනාධිපති ලේකම් කාර්යාලය", categoryId: 1, lat: 6.9288, lng: 79.8449),
    VipPlace(sinhalaName: "අරලියගහ මන්දිරය (Temple Trees)", categoryId: 1, lat: 6.9175, lng: 79.8485),
    VipPlace(sinhalaName: "පාර්ලිමේන්තු සංකීර්ණය", categoryId: 1, lat: 6.8906, lng: 79.9189),
    VipPlace(sinhalaName: "ජනාධිපති මන්දිරය (කොටුව)", categoryId: 1, lat: 6.9355, lng: 79.8430),

    // 2. ආරක්ෂක මධ්‍යස්ථාන
    VipPlace(sinhalaName: "ආරක්ෂක අමාත්‍යාංශය (අකුරේගොඩ)", categoryId: 2, lat: 6.8891, lng: 79.9325),
    VipPlace(sinhalaName: "පොලිස් මූලස්ථානය (කොටුව)", categoryId: 2, lat: 6.9332, lng: 79.8458),
    VipPlace(sinhalaName: "විශේෂ කාර්ය බලකා මූලස්ථානය (STF HQ)", categoryId: 2, lat: 6.9065, lng: 79.8782),

    // 3. තානාපති කාර්යාල
    VipPlace(sinhalaName: "ඉන්දියානු මහ කොමසාරිස් (Indian HC)", categoryId: 3, lat: 6.9126, lng: 79.8489),
    VipPlace(sinhalaName: "ඇමරිකානු තානාපති (US Emb)", categoryId: 3, lat: 6.9148, lng: 79.8481),
    VipPlace(sinhalaName: "ජපන් තානාපති (Japan Emb)", categoryId: 3, lat: 6.9114, lng: 79.8588),
    VipPlace(sinhalaName: "බ්‍රිතාන්‍ය මහ කොමසාරිස් (UK HC)", categoryId: 3, lat: 6.9092, lng: 79.8695),
    VipPlace(sinhalaName: "චීන තානාපති (China Emb)", categoryId: 3, lat: 6.9068, lng: 79.8732),
    VipPlace(sinhalaName: "රුසියානු තානාපති (Russian Emb)", categoryId: 3, lat: 6.9081, lng: 79.8711),
    VipPlace(sinhalaName: "ඕස්ට්‍රේලියානු මහ කොමසාරිස් (Aus HC)", categoryId: 3, lat: 6.9098, lng: 79.8655),

    // 4. තරු පන්තියේ හෝටල්
    VipPlace(sinhalaName: "ෂැංග්‍රි-ලා හෝටලය (Shangri-La)", categoryId: 4, lat: 6.9284, lng: 79.8442),
    VipPlace(sinhalaName: "කිංග්ස්බරි හෝටලය (The Kingsbury)", categoryId: 4, lat: 6.9329, lng: 79.8419),
    VipPlace(sinhalaName: "සිනමන් ග්‍රෑන්ඩ් (Cinnamon Grand)", categoryId: 4, lat: 6.9179, lng: 79.8489),
    VipPlace(sinhalaName: "ටාජ් සමුද්‍රා (Taj Samudra)", categoryId: 4, lat: 6.9225, lng: 79.8465),

    // 5. හෙලිපෑඩ් සහ වරාය
    VipPlace(sinhalaName: "ගුවන් හමුදා හෙලිපෑඩ් (රයිෆල් ග්‍රීන්)", categoryId: 5, lat: 6.9278, lng: 79.8505),
    VipPlace(sinhalaName: "කොළඹ වරාය (Colombo Port)", categoryId: 5, lat: 6.9445, lng: 79.8452),

    // 6. VIP රෝහල්
    VipPlace(sinhalaName: "කොළඹ ජාතික රෝහල", categoryId: 6, lat: 6.9186, lng: 79.8689),
    VipPlace(sinhalaName: "නවලෝක රෝහල", categoryId: 6, lat: 6.9221, lng: 79.8535),
    VipPlace(sinhalaName: "ආසිරි සර්ජිකල් රෝහල", categoryId: 6, lat: 6.8942, lng: 79.8775),

    // 7. සම්මන්ත්‍රණ සහ ක්‍රීඩා
    VipPlace(sinhalaName: "බණ්ඩාරනායක සම්මන්ත්‍රණ ශාලාව (BMICH)", categoryId: 7, lat: 6.9016, lng: 79.8731),
    VipPlace(sinhalaName: "නෙළුම් පොකුණ රඟහල", categoryId: 7, lat: 6.9108, lng: 79.8633),
    VipPlace(sinhalaName: "ආර්. ප්‍රේමදාස ක්‍රීඩාංගණය", categoryId: 7, lat: 6.9396, lng: 79.8722),

    // 8. ඓතිහාසික සහ ආගමික
    VipPlace(sinhalaName: "නිදහස් චතුරස්‍රය (Independence Square)", categoryId: 8, lat: 6.9033, lng: 79.8675),
    VipPlace(sinhalaName: "ගංගාරාම විහාරස්ථානය", categoryId: 8, lat: 6.9167, lng: 79.8566),

    // 9. ගිනි නිවීම් සහ පොලීසිය
    VipPlace(sinhalaName: "කොළඹ ගිනි නිවීමේ මූලස්ථානය", categoryId: 9, lat: 6.9205, lng: 79.8622),
    VipPlace(sinhalaName: "කුරුඳුවත්ත පොලිස් ස්ථානය", categoryId: 9, lat: 6.9085, lng: 79.8662),

    // 10. යුද හමුදා කඳවුරු
    VipPlace(sinhalaName: "පනාගොඩ යුද හමුදා කඳවුර", categoryId: 10, lat: 6.8482, lng: 80.0255),
    VipPlace(sinhalaName: "නාවික හමුදා මූලස්ථානය (කොටුව)", categoryId: 10, lat: 6.9382, lng: 79.8445),

    // 11. ප්‍රධාන කලර් ලයිට්
    VipPlace(sinhalaName: "ලිප්ටන් වටරවුම (Lipton Circus)", categoryId: 11, lat: 6.9145, lng: 79.8632),
    VipPlace(sinhalaName: "බොරැල්ල මංසන්ධිය (Borella Junction)", categoryId: 11, lat: 6.9149, lng: 79.8778),
    VipPlace(sinhalaName: "කොල්ලුපිටිය මංසන්ධිය", categoryId: 11, lat: 6.9112, lng: 79.8502),
  ];
}