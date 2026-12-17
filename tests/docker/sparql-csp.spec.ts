import { test, expect } from "@playwright/test";

const ENDPOINT = "https://endpoint-runtime.example/sparql";
const IRI = "http://id.insee.fr/geo/region/11";

test("une requete s'execute dans l'editeur sans violation de CSP", async ({ page }) => {
    await page.addInitScript(() => {
        const violations: string[] = [];
        (window as unknown as { cspViolations: string[] }).cspViolations = violations;
        document.addEventListener("securitypolicyviolation", event => {
            violations.push(`${event.effectiveDirective} ${event.blockedURI}`);
        });
    });
    await page.route(`${ENDPOINT}**`, route =>
        route.fulfill({
            headers: {
                "Access-Control-Allow-Origin": "*",
                "Access-Control-Allow-Headers": "*",
                "Content-Type": "application/sparql-results+json"
            },
            body: JSON.stringify({
                head: { vars: ["s"] },
                results: { bindings: [{ s: { type: "uri", value: IRI } }] }
            })
        })
    );

    await page.route(/\/\/(prefix\.cc|lov\.linkeddata\.es)\//, route =>
        route.fulfill({ headers: { "Access-Control-Allow-Origin": "*" }, json: {} })
    );

    await page.goto("/sparql/");
    await page.locator(".yasqe_queryButton").click();

    await expect(page.locator(".yasr_results")).toContainText("region/11");
    expect(
        await page.evaluate(() => (window as unknown as { cspViolations: string[] }).cspViolations)
    ).toEqual([]);
});
