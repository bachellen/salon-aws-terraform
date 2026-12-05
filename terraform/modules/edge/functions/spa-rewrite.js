// CloudFront Function (viewer request), attached ONLY to the default (S3) behavior.
// React Router paths like /bookings or /staff have no file in S3: serve index.html and
// let the browser-side router render the page. Real files (/assets/app.1a2b.js,
// /favicon.ico) contain a dot and pass through unchanged. /api/* never runs this code,
// so API status codes (401, 403, 404...) reach the browser untouched.
function handler(event) {
  var request = event.request;
  if (request.uri.indexOf('.') === -1) {
    request.uri = '/index.html';
  }
  return request;
}
