import '/backend/api_requests/api_calls.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'social_auth_component_widget.dart' show SocialAuthComponentWidget;
import 'package:flutter/material.dart';

class SocialAuthComponentModel
    extends FlutterFlowModel<SocialAuthComponentWidget> {
  ///  State fields for stateful widgets in this component.

  // Stores action output result for [Backend Call - API (Login)] action in btnGmailAuth widget.
  ApiCallResponse? googleAuthResp;

  // Stores action output result for [Backend Call - API (Login)] action in btnAppleAuth widget.
  ApiCallResponse? appleAuthResp;

  @override
  void initState(BuildContext context) {}

  @override
  void dispose() {}
}
