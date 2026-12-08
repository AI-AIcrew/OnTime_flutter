/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const { setGlobalOptions } = require("firebase-functions");
const { onRequest } = require("firebase-functions/v2/https");
const { GoogleGenAI } = require("@google/genai");
// const logger = require("firebase-functions/logger");

// For cost control, you can set the maximum number of containers that can be
// running at the same time. This helps mitigate the impact of unexpected
// traffic spikes by instead downgrading performance. This limit is a
// per-function limit. You can override the limit for each function using the
// `maxInstances` option in the function's options, e.g.
// `onRequest({ maxInstances: 5 }, (req, res) => { ... })`.
// NOTE: setGlobalOptions does not apply to functions using the v1 API. V1
// functions should each use functions.runWith({ maxInstances: 10 }) instead.
// In the v1 API, each function can only serve one request per container, so
// this will be the maximum concurrent request count.
setGlobalOptions({ maxInstances: 10 });

// Create and deploy your first functions
// https://firebase.google.com/docs/functions/get-started

// exports.helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });
exports.checkNaverConfig = onRequest((request, response) => {
  const clientId = process.env.NAVER_CLIENT_ID;
  const clientSecret = process.env.NAVER_CLIENT_SECRET;

  response.json({
    clientIdLoaded: Boolean(clientId),
    clientSecretLoaded: Boolean(clientSecret),
  });
});
// GPS 좌표를 네이버 도로명 주소로 변환
exports.reverseGeocode = onRequest(
  { cors: true },
  async (request, response) => {
    if (request.method !== "POST") {
      return response.status(405).json({
        success: false,
        message: "POST 요청만 허용됩니다.",
      });
    }

    try {
      const latitude = Number(request.body?.latitude);
      const longitude = Number(request.body?.longitude);

      if (
        !Number.isFinite(latitude) ||
        !Number.isFinite(longitude) ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180
      ) {
        return response.status(400).json({
          success: false,
          message: "올바른 GPS 좌표를 입력해주세요.",
        });
      }

      const clientId = process.env.NAVER_CLIENT_ID;
      const clientSecret = process.env.NAVER_CLIENT_SECRET;

      if (!clientId || !clientSecret) {
        return response.status(500).json({
          success: false,
          message: "네이버 API 인증 정보를 확인해주세요.",
        });
      }

      const params = new URLSearchParams({
        coords: `${longitude},${latitude}`,
        sourcecrs: "epsg:4326",
        orders: "roadaddr,addr,legalcode",
        output: "json",
      });

      const naverResponse = await fetch(
        `https://maps.apigw.ntruss.com/map-reversegeocode/v2/gc?${params}`,
        {
          method: "GET",
          headers: {
            "x-ncp-apigw-api-key-id": clientId,
            "x-ncp-apigw-api-key": clientSecret,
          },
        }
      );

      if (!naverResponse.ok) {
        console.error(
          "네이버 Reverse Geocoding 오류:",
          naverResponse.status
        );

        return response.status(502).json({
          success: false,
          message: "네이버 주소 변환 서비스 요청에 실패했습니다.",
        });
      }

      const result = await naverResponse.json();

      const addressResult = result.results?.find(
        (item) => item.name === "roadaddr"
      ) || result.results?.find(
        (item) => item.name === "addr"
      ) || result.results?.find(
        (item) => item.name === "legalcode"
      );

      if (!addressResult) {
        return response.status(404).json({
          success: false,
          message: "해당 위치의 주소를 찾을 수 없습니다.",
        });
      }

      const region = addressResult.region || {};
      const land = addressResult.land || {};

      const areaNames = [
        region.area1?.name,
        region.area2?.name,
        region.area3?.name,
        ...(addressResult.name === "addr"
          ? [region.area4?.name]
          : []),
      ].filter(Boolean);

      let address = areaNames.join(" ");

      if (addressResult.name === "roadaddr") {
        address = [
          address,
          land.name,
          land.number1,
        ].filter(Boolean).join(" ");
      } else if (addressResult.name === "addr") {
        address = [
          address,
          land.number1,
          land.number2,
        ].filter(Boolean).join("-");
      }

      return response.status(200).json({
        success: true,
        address: address,
        addressType: addressResult.name,
      });
    } catch (error) {
      console.error("주소 변환 오류:", error);

      return response.status(500).json({
        success: false,
        message: "주소 변환 중 오류가 발생했습니다.",
      });
    }
  }
);

// Gemini 자연어 일정 분석

exports.analyzeSchedule = onRequest(
  { cors: true, timeoutSeconds: 120 },
  async (request, response) => {
    if (request.method !== "POST") {
      return response.status(405).json({
        success: false,
        message: "POST 요청만 허용됩니다.",
      });
    }

    try {
      const userInput = request.body?.text;
      console.log("일정 분석 입력:", userInput);

      if (typeof userInput !== "string" || !userInput.trim()) {
        return response.status(400).json({
          success: false,
          message: "일정 내용을 입력해주세요.",
        });
      }

      if ([...userInput.trim()].length > 100) {
        return response.status(400).json({
          success: false,
          message: "일정 내용은 최대 100자까지 입력할 수 있습니다.",
        });
      }

      const apiKey = process.env.GEMINI_API_KEY;
      const model = process.env.GEMINI_MODEL;
      console.log("사용 모델:", model);

      if (!apiKey || !model) {
        return response.status(500).json({
          success: false,
          message: "AI 서비스 설정을 확인해주세요.",
        });
      }

      const ai = new GoogleGenAI({ apiKey });

      const today = new Intl.DateTimeFormat("en-CA", {
        timeZone: "Asia/Seoul",
      }).format(new Date());
      console.log("오늘 날짜:", today);


      const prompt = `
당신은 대학생의 일정 등록을 돕는 AI 비서입니다.

사용자의 입력에서 일정 정보를 최대한 정확하게 추출하세요.

[추출 규칙]
1. title: 일정의 핵심 내용을 짧은 제목으로 작성합니다.
2. date: 날짜를 YYYY-MM-DD 형식으로 변환합니다.
   - 오늘: ${today}
   - 내일: 오늘 날짜에서 하루 뒤입니다.
   - 모레: 오늘 날짜에서 이틀 뒤입니다.
3. startTime: 시작 시간을 24시간제 HH:mm 형식으로 변환합니다.
   - 오후 2시 = 14:00
   - 오전 9시 = 09:00
4. location: 일정이 진행되는 장소를 추출합니다.
5. mobilityMode:
   - 도보, 걸어서 = walking
   - 자전거 = bicycle
   - 킥보드 = kickboard
   - 자동차, 운전 = driving
6. memo: 일정과 관련된 추가 설명을 추출합니다.
7. 사용자가 명확하게 말하지 않은 항목만 null로 반환합니다.
8. 일부 정보가 없더라도 다른 정보까지 null로 만들지 마세요.

[출력 예시]
입력: 내일 오후 2시에 도서관에서 팀 회의가 있어. 자전거로 갈 거야.

출력:
{
  "title": "팀 회의",
  "date": "내일 날짜",
  "startTime": "14:00",
  "location": "도서관",
  "mobilityMode": "bicycle",
  "memo": null
}

반드시 JSON 데이터만 반환하세요.

오늘 날짜: ${today}
사용자 입력: ${userInput.trim()}
`;
      const startTime = Date.now();
      console.log("Gemini API 요청 시작");

      let result;
      const maxAttempts = 1;

      for (let attempt = 1; attempt <= maxAttempts; attempt++) {
        try {
          console.log(`Gemini API 요청 (${attempt}/${maxAttempts})`);

          result = await ai.models.generateContent({
            model,
            contents: prompt,
            config: {
              responseMimeType: "application/json",
              responseSchema: {
                type: "OBJECT",
                properties: {
                  title: { type: "STRING", nullable: true },
                  date: { type: "STRING", nullable: true },
                  startTime: { type: "STRING", nullable: true },
                  location: { type: "STRING", nullable: true },
                  mobilityMode: { type: "STRING", nullable: true },
                  memo: { type: "STRING", nullable: true },
                },
                required: [
                  "title",
                  "date",
                  "startTime",
                  "location",
                  "mobilityMode",
                  "memo",
                ],
              },
            },
          });

          break;
        } catch (error) {
          const isTemporaryError =
            error.status === 503 ||
            error.status === 429 ||
            error.status === 500 ||
            error.status === "UNAVAILABLE";

          if (!isTemporaryError || attempt === maxAttempts) {
            throw error;
          }

          const delay = attempt * 2000;

          console.log(
            `Gemini 일시 오류 (${error.status}). ${delay / 1000}초 후 재시도합니다.`
          );

          await new Promise((resolve) => setTimeout(resolve, delay));
        }
      }

      console.log(
        "Gemini 응답 소요 시간:",
        ((Date.now() - startTime) / 1000).toFixed(2),
        "초"
      );
      console.log("Gemini 원본 응답:", result.text);
      const parsed = JSON.parse(result.text);
      const endTime = Date.now();
      console.log("Gemini API 응답 시간:", endTime - startTime, "ms");

      return response.status(200).json({
        success: true,
        data: parsed,
      });
    } catch (error) {
      console.error("Gemini 일정 분석 오류:", error);

      return response.status(500).json({
        success: false,
        message: "일정 분석 중 오류가 발생했습니다.",
      });
    }
  },
);
