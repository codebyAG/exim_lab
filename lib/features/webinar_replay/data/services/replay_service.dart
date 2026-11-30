import 'package:exim_lab/core/constants/api_constants.dart';
import 'package:exim_lab/core/functions/api_call.dart';
import 'package:exim_lab/features/webinar_replay/data/models/replay_models.dart';

class ReplayService {
  /// Never throws: any failure means "no replay", so home never breaks.
  Future<ReplayData?> current() async {
    try {
      return await callApi<ReplayData?>(
        ApiConstants.webinarReplayCurrent,
        logErrorEvent: false,
        parser: ReplayData.fromResponse,
      );
    } catch (_) {
      return null;
    }
  }

  /// Throws [ApiException]; the caller branches on its code.
  Future<ReplayComment> postComment({
    required String webinarId,
    required String text,
    required int atSecond,
  }) {
    return callApi<ReplayComment>(
      ApiConstants.webinarReplayComments(webinarId),
      methodType: MethodType.post,
      logErrorEvent: false,
      requestData: {'text': text, 'atSecond': atSecond},
      parser: (json) => ReplayComment.fromJson((json as Map)['data'] as Map),
    );
  }
}
