/// Tanzania district / local-government suggestions compiled from the
/// National Bureau of Statistics 2022 Administrative Units Population
/// Distribution Report. These are selectable starting points; users may
/// still type a ward, neighbourhood, street or landmark manually.
const Map<String, List<String>> tanzaniaCouncilsByRegion = {
  'Dodoma': ['Kondoa', 'Kondoa Town', 'Mpwapwa', 'Kongwa', 'Chamwino', 'Dodoma City', 'Bahi', 'Chemba'],
  'Arusha': ['Monduli', 'Meru', 'Arusha', 'Longido', 'Karatu', 'Ngorongoro', 'Arusha City'],
  'Kilimanjaro': ['Rombo', 'Mwanga', 'Same', 'Moshi Municipal', 'Moshi', 'Hai', 'Siha'],
  'Tanga': ['Lushoto', 'Bumbuli', 'Korogwe', 'Korogwe Town', 'Muheza', 'Tanga City', 'Pangani', 'Handeni', 'Handeni Town', 'Kilindi', 'Mkinga'],
  'Morogoro': ['Kilosa', 'Morogoro', 'Morogoro Municipal', 'Mlimba', 'Ifakara', 'Ulanga', 'Malinyi', 'Mvomero', 'Gairo'],
  'Pwani': ['Bagamoyo', 'Chalinze', 'Kibaha', 'Kibaha Town', 'Kisarawe', 'Mkuranga', 'Rufiji', 'Mafia'],
  'Dar es Salaam': ['Kinondoni', 'Dar es Salaam City', 'Temeke', 'Kigamboni', 'Ubungo'],
  'Lindi': ['Kilwa', 'Mtama', 'Lindi Municipal', 'Nachingwea', 'Liwale', 'Ruangwa'],
  'Mtwara': ['Mtwara', 'Nanyamba Town', 'Mtwara Municipal', 'Newala', 'Newala Town', 'Masasi', 'Masasi Town', 'Tandahimba', 'Nanyumbu'],
  'Ruvuma': ['Tunduru', 'Songea', 'Songea Municipal', 'Madaba', 'Mbinga', 'Mbinga Town', 'Nyasa', 'Namtumbo'],
  'Iringa': ['Iringa', 'Iringa Municipal', 'Mafinga Town', 'Mufindi', 'Kilolo'],
  'Mbeya': ['Chunya', 'Mbeya', 'Mbeya City', 'Kyela', 'Rungwe', 'Busokelo', 'Mbarali'],
  'Singida': ['Iramba', 'Singida', 'Singida Municipal', 'Manyoni', 'Itigi', 'Ikungi', 'Mkalama'],
  'Tabora': ['Nzega Town', 'Nzega', 'Igunga', 'Uyui', 'Urambo', 'Sikonge', 'Tabora Municipal', 'Kaliua'],
  'Rukwa': ['Kalambo', 'Sumbawanga', 'Sumbawanga Municipal', 'Nkasi'],
  'Kigoma': ['Kibondo', 'Kasulu', 'Kasulu Town', 'Kigoma', 'Kigoma Municipal', 'Uvinza', 'Buhigwe', 'Kakonko'],
  'Shinyanga': ['Ushetu', 'Kahama Municipal', 'Msalala', 'Kishapu', 'Shinyanga', 'Shinyanga Municipal'],
  'Kagera': ['Karagwe', 'Bukoba', 'Bukoba Municipal', 'Muleba', 'Biharamulo', 'Ngara', 'Kyerwa', 'Missenyi'],
  'Mwanza': ['Ukerewe', 'Magu', 'Mwanza City', 'Kwimba', 'Sengerema', 'Buchosa', 'Ilemela', 'Misungwi'],
  'Mara': ['Tarime', 'Tarime Town', 'Serengeti', 'Musoma', 'Musoma Municipal', 'Bunda', 'Bunda Town', 'Butiama', 'Rorya'],
  'Manyara': ['Babati', 'Babati Town', 'Hanang', 'Mbulu', 'Mbulu Town', 'Simanjiro', 'Kiteto'],
  'Njombe': ['Njombe', 'Njombe Town', 'Makambako Town', 'Ludewa', 'Makete', "Wanging'ombe"],
  'Katavi': ['Mpanda Municipal', 'Nsimbo', 'Tanganyika', 'Mlele', 'Mpimbwe'],
  'Simiyu': ['Bariadi', 'Bariadi Town', 'Itilima', 'Meatu', 'Maswa', 'Busega'],
  'Geita': ['Geita', 'Geita Town', "Nyang'hwale", 'Mbogwe', 'Bukombe', 'Chato'],
  'Songwe': ['Momba', 'Tunduma Town', 'Songwe', 'Mbozi', 'Ileje'],
  // Keep the app's existing English Zanzibar region labels for compatibility
  // with saved seller profiles while offering current council suggestions.
  'Zanzibar North': ['Kaskazini A', 'Kaskazini B', 'Kaskazini B Town'],
  'Zanzibar South': ['Kati', 'Kusini'],
  'Zanzibar West': ['Mjini', 'Magharibi A', 'Magharibi B'],
  'Pemba North': ['Wete', 'Wete Town', 'Micheweni'],
  'Pemba South': ['Chake Chake', 'Mkoani'],
};

/// Region labels used by the existing seller profile form. These retain the
/// app's current English Zanzibar names to avoid rewriting saved profile data.
const List<String> tanzaniaSellerRegions = [
  'Arusha', 'Dar es Salaam', 'Dodoma', 'Geita', 'Iringa', 'Kagera', 'Katavi',
  'Kigoma', 'Kilimanjaro', 'Lindi', 'Manyara', 'Mara', 'Mbeya', 'Morogoro',
  'Mtwara', 'Mwanza', 'Njombe', 'Pemba North', 'Pemba South', 'Pwani',
  'Rukwa', 'Ruvuma', 'Shinyanga', 'Simiyu', 'Singida', 'Songwe', 'Tabora',
  'Tanga', 'Zanzibar North', 'Zanzibar South', 'Zanzibar West',
];
