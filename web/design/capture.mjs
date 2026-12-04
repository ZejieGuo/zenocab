import { chromium } from 'playwright-core'
import { fileURLToPath } from 'node:url'

const url = process.argv[2] ?? 'http://127.0.0.1:4173/'
const browser = await chromium.launch()

try {
  for (const [name, viewport] of Object.entries({
    desktop: { width: 1440, height: 1000 },
    mobile: { width: 390, height: 844 },
  })) {
    const page = await browser.newPage({ viewport, reducedMotion: 'reduce' })
    const capture = screen => page.screenshot({
      path: fileURLToPath(new URL(`${screen}-${name}.jpg`, import.meta.url)),
      fullPage: true,
      type: 'jpeg',
      quality: 85,
    })
    await page.clock.install()
    await page.goto(url)
    await page.getByRole('heading', { name: 'Create a deck' }).waitFor()
    await page.locator('.hero img').evaluate(image => image.decode())
    await capture('studio')

    await page.getByRole('button', { name: 'Play sample' }).click()
    await page.getByRole('button', { name: 'der Wald', exact: true }).click()
    await capture('tutorial')

    await page.getByRole('button', { name: 'forest', exact: true }).click()
    await page.getByRole('button', { name: 'Start timed deck' }).click()
    await page.getByLabel('Clue type').selectOption('image')
    await page.clock.runFor(7300)
    await page.locator('.target-bubble img').first().waitFor()
    await page.locator('.target-bubble img').evaluateAll(images => Promise.all(images.map(image => image.decode())))
    await capture('matching')
    await page.close()
    console.log(`Captured and checked ${name} studio, tutorial, and picture matching.`)
  }
} finally {
  await browser.close()
}
