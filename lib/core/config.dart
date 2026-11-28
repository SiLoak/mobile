const String kBaseUrl = String.fromEnvironment(
  'SILOAK_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000',
);

const String kGoogleServerClientId = String.fromEnvironment(
  'SILOAK_GOOGLE_CLIENT_ID',
  defaultValue:
      '324904877864-mgo77iv0ka0avvv6vhs58tfnh2re59ac.apps.googleusercontent.com',
);

Uri get kBaseUri => Uri.parse(kBaseUrl);
